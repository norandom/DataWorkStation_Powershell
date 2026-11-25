# Disk and trace cleanup

Windows and trace cleanup are plan-first. Their default commands inspect only; deletion requires `-Run`, and recovery
state has an additional confirmation switch.

## Local configuration

Machine-specific settings now live in the ignored root `config.json`:

```powershell
Copy-Item config.sample.json config.json
workstation-config
workstation-config -Json
```

The file owns the terminal font, four WSL distribution/user boundaries, trace and event-log archive
roots, Defender exclusions, and trace retention. The portable schema is
`config/local-config.schema.json`. Secret-bearing files such as `.licenses.yaml` remain separate;
they are credentials rather than workstation routing settings.

This workstation uses `E:\Traces` for new CPU profiles, ETL, packet captures, development event-log
sessions, dumps, and TTD output. Event-log archives remain separate under `E:\Logs`, so trace cleanup
cannot remove them.

## WSL disk compaction

Preview or compact a named distribution (names are case-insensitive):

```powershell
compact-wsl Debian -WhatIf
compact-wsl Debian
compact-wsl Debian-MW
```

The standalone equivalent is `pwsh -NoProfile -File .\scripts\Invoke-WslCompaction.ps1 -Distribution Debian`.
The command resolves the current user's registered WSL 2 disk, requests administrator rights through
Windows sudo, runs `fstrim /` as Linux root and `sync`, terminates only the selected distribution,
then uses `Optimize-VHD -Mode Full` after verifying the disk has detached. If WSL retains the disk
and no distributions are running, it shuts down the idle WSL VM to release it. It reports before/after
file sizes and reclaimed GiB. A stopped distribution starts briefly for trim, which can start its
normal services. Sessions and containers in that distribution stop; the distribution remains stopped
afterward. Close its work before running the command, and do not start it again during compaction.

`-WhatIf` resolves the target without starting WSL, elevating, or changing the disk. Unknown names,
WSL 1, sparse disks, missing Hyper-V tools, trim failures, and disks that remain attached fail without
attempting compaction. It does not delete Linux files, change virtual capacity, modify sparse policy,
or stop other distributions. Space recovered depends on the free blocks available inside Linux.

## Developer caches and temporary builds

Inspect or configure Windows developer storage explicitly:

```powershell
pwsh -NoProfile -File .\scripts\Set-DeveloperStorage.ps1 -Mode Test -Root D:\BuildArtifacts
pwsh -NoProfile -File .\scripts\Set-DeveloperStorage.ps1 -Mode Ensure -Root D:\BuildArtifacts -MigrateCaches
```

The resource migrates uv, npm, Cargo home, pip, Bun, Go, NuGet, Playwright and Deno caches and the default pnpm store,
keeping compatibility junctions at the original locations. It sets current-user environment variables
for those tools and Cargo build output, sets the public debugger symbol cache, and configures pnpm's global store directory. Existing
project `target` directories are not migrated. `PowerShellProfile` uses the configured
`DEVELOPER_TEMP` directory for `TEMP` and `TMP` in developer shells and child processes.
Developer jobs must run from their repository and use tool/project subdirectories beneath the
artifact root for disposable output. The repository's `AGENTS.md` forbids generated directories at
drive roots. These defaults and instructions do not sandbox unrelated programs or other repositories;
they do not change filesystem ACLs. Pass an explicit build/output directory when a tool does not
honor its cache or temporary-directory settings.
Reopen terminals and development applications after configuration. Kondo handles project build
directories; use package-manager commands such as `uv cache prune` for shared caches.

WSL distributions can be moved while stopped with `wsl --manage Debian --move D:\Debian`.
Use a new destination directory and keep the registered distribution name. `compact-wsl` resolves
the registered path, so it continues to work after relocation.

### Tool-cache cleanup

Use the human command from a repository working directory:

```powershell
cleanup-dev                         # read-only plan, all supported tools
cleanup-dev -Target Uv -Measure     # measure just this cache
cleanup-dev -Target Dagger -Measure # query the already-running pinned engine
cleanup-dev -Target Uv,Pnpm,Dagger -Run
cleanup-dev -Target Uv,Pnpm,Dagger -Run -Force
cleanup-dev -Target Npm -Purge -Run
cleanup-dev -Target Npx -Purge -Force -Run
```

Without a loaded profile, use `pwsh -NoProfile -File .\scripts\Invoke-DeveloperCleanup.ps1`
with the same options. PowerShell array arguments are easiest through `cleanup-dev` or direct
script invocation (`& .\scripts\Invoke-DeveloperCleanup.ps1 -Target Uv,Pnpm`).
`-Json` emits the plan, argument arrays, statuses and optional inventory for automation.
`-Run -WhatIf` previews the execution boundary without running cleanup commands.

Only tool-owned caches and the configured global Cargo target are in scope. No project names,
project build-directory discovery, temporary-directory sweeps, session history, backup deletion,
Docker image pruning or volume pruning are included. Plans do not start Docker Desktop or Dagger.
Busy tools are skipped normally; only blocked or failed actions cause a failing run. JSON exposes
`HasSkippedActions` independently of `Succeeded`. Node processes block npm/pnpm only when their command
lines identify the relevant package manager, reference its cache, or cannot be read. uv processes
still block unforced cleanup because they can hold uv cache locks for the lifetime of a command.
`-Force` bypasses the script's busy checks for Uv, Npm, Npx and Pnpm only; it also passes uv's native
`--force` to bypass its in-use check. This can conflict with concurrent cache users; it is an explicit
override, not a guarantee of safe concurrent deletion. pnpm receives no unsupported force flag.
Force does not imply `-Purge`, bypass path validation, stop processes, or override Cargo/Dagger guards.
Missing tools and intentionally unsupported cleanup modes are reported as skipped.

| Target | Routine mode | Explicit `-Purge` mode |
| --- | --- | --- |
| Uv | `uv cache prune` | `uv cache clean` |
| Npm | `npm cache verify` (also collects unneeded data) | `npm cache clean --force` |
| Npx | Report only | `npm cache npx rm --force` (requires a recent npm) |
| Pnpm | `pnpm store prune`, using configured `store-dir` | Skipped; use routine pruning |
| Cargo | Report only; Cargo manages download-cache aging | Clean global `CARGO_TARGET_DIR`, with an explicit manifest |
| Bun | Report only | `bun pm cache rm` |
| Pip | Report only | `pip cache purge` |
| Go | Report only; Go ages build cache | `go clean -cache`; module downloads retained |
| Nuget | Report only | `dotnet nuget locals global-packages --clear` |
| Dagger | Prune with configured disk-space targets | Prune all releasable engine cache entries |

Full purges require named targets; `-Target All -Purge` is rejected. Cache environment variables and
pnpm's configured store are honored, but paths outside `DEVELOPER_STORAGE_ROOT`, drive roots and
paths traversing junctions are rejected. The script invokes native cleanup commands; it does not
recursively delete arbitrary directories. Future installs/builds may need downloads and rebuilding.

Cargo's installed executables and metadata in `CARGO_HOME` are retained. To clear the **whole shared
global build target**, first stop Rust builds and editor background checks, then pass a real manifest:

```powershell
cleanup-dev -Target Cargo -Purge -CargoManifest D:\Source\your-crate\Cargo.toml
cleanup-dev -Target Cargo -Purge -CargoManifest D:\Source\your-crate\Cargo.toml -Run
```

The manifest supplies Cargo workspace context; it does **not** limit deletion to that project.
Only the configured global `CARGO_TARGET_DIR` is selected. The command overrides Cargo's intermediate
build directory to the same reviewed location and requires the target's `.rustc_info.json` marker.
It neither discovers nor cleans project-specific build trees.

### Cache budgets and rapid growth

`config/developer-cleanup.psd1` contains editable advisory budgets. `-Measure` reports logical file
sizes against them for selected tool caches; it can be slow for millions of files. It skips links,
reports enumeration errors and may count hard-linked data more than once. These figures are **not**
reclaimable disk-space estimates. Inventory is measured before cleanup. Save successive JSON reports
to a tool-specific artifact directory if you want to compare growth over time.

There is no universal hard maximum across these tools. Exceeding an advisory budget never causes
automatic deletion. Cargo's downloaded dependencies and Go's compiled cache have native age-based
collection; Cargo build targets, npm and uv need separate cleanup policy. Build-output growth can
dominate downloaded package caches. Purging downloads will not shrink unrelated build trees.

Dagger routine runs use the configuration's `MaxUsedSpace = 40GB`, `TargetSpace = 30GB`,
`ReservedSpace = 10GB` and `MinFreeSpace = 20GB`. These are GC targets inside the Docker Desktop data disk,
not a hard quota. The script uses `Invoke-Dagger.ps1` and the pinned engine, verifies the current
`desktop-linux` Docker context, and requires the exact engine container to be running. It never removes
the engine, its volume, other containers or Debian Docker data. Engine GC preserves unreleasable
entries, so a target may not be reachable. Reclaiming guest space does not automatically shrink the
Windows VHDX; compaction remains a separate explicit operation.

These Dagger targets apply to **explicit cleanup runs**, not continuously. To make Dagger enforce
automatic GC targets between runs, persist a `gc` policy in its mounted `/etc/dagger/engine.json`
and restart the engine in an idle window. This script does not change that configuration or restart
running services. See [Dagger engine configuration](https://docs.dagger.io/reference/config-files/engine-json/),
[Cargo cache configuration](https://doc.rust-lang.org/cargo/reference/config.html#cache),
[uv cache management](https://docs.astral.sh/uv/concepts/cache/),
[npm cache](https://docs.npmjs.com/cli/cache/) and [pnpm store](https://pnpm.io/cli/store).

## Protect drive roots

Inspect root-only write grants with `pwsh -NoProfile -File .\scripts\Set-DriveRootWriteAccess.ps1 -Mode Test`.
Apply explicitly with `sudo pwsh -NoProfile -File .\scripts\Set-DriveRootWriteAccess.ps1 -Mode Ensure -BackupPath D:\BuildArtifacts\acl-backups\drive-roots.json`.
This removes broad root-only write grants from C: and D:, preserving inherited subdirectory rights,
SYSTEM and administrator access. Normal users cannot create new root entries; elevated administrators
can still maintain the drive. Restore the saved DACLs with the same command using `-Mode Restore`
and the exact backup path. No recursive permission reset or deny ACE is applied.

## Windows cleanup

Review the exact plan through Windows sudo. The command remains read-only without `-Run`, but
elevation is needed to inventory restore points and VSS shadow copies accurately:

```powershell
cleanup-windows
cleanup-windows -Json
```

Run the reviewed profile through Windows sudo:

```powershell
cleanup-windows -Run -ConfirmRestorePoints
```

The profile runs DISM component-store cleanup without `/ResetBase`, then runs an allowlisted Disk
Cleanup selection for Windows Update cleanup, delivery-optimization data, setup/upgrade logs,
temporary files, diagnostic archives, and Windows Error Reporting queues. It temporarily assigns a
private `StateFlags` value to every Disk Cleanup handler and restores the previous registry values
afterward, so an existing `cleanmgr` profile is not overwritten.

Microsoft defines `/sagerun` as enumerating all eligible volumes; its `/d` option is ignored in that
mode. The command therefore reports Disk Cleanup as an all-eligible-volume action. The configured
`C:` system volume applies to DISM and restore-point/shadow-copy inventory and deletion. If that
inventory cannot be completed, run mode stops before any cleanup begins.

The profile explicitly preserves Prefetch, live event logs, Direct3D shader cache, thumbnail cache,
crash dumps, minidumps, driver packages, Downloads, Recycle Bin, previous Windows installations,
and Windows ESD files. Preserving Prefetch, shaders, and thumbnails avoids predictable cache rebuilds
and the resulting post-cleanup slowdown. Event-log channels and the archives under `paths.eventLogs`
are outside the cleanup target.

Restore points use the same VSS storage as other shadow copies. The configured profile keeps the
newest C: shadow copy and deletes older copies with `vssadmin`; this is irreversible and can remove
recovery history used by System Restore or Previous Versions. For that reason `-Run` without
`-ConfirmRestorePoints` fails before any cleanup begins. The command never creates a replacement
restore point and never restarts Windows. When no older shadow copies exist, the confirmation is not
required because that destructive action is disabled in the computed plan.

## Trace cleanup

The default retention comes from `cleanup.traces.retentionDays` in `config.json`:

```powershell
cleanup-traces
cleanup-traces -Json
cleanup-traces -RetentionDays 30
cleanup-traces -Run -ConfirmCleanup
```

Only top-level items under the resolved `paths.traces` root whose newest content is older than the
cutoff are candidates. A `state.json` or `session.json` marked active is always preserved. Invalid
session metadata fails safe and is treated as active. Recent items, the trace root itself, paths
outside that root, and the separate event-log archive root are never removed. Use
`-RetentionDays 0` to plan all inactive trace items before choosing whether to run it.
