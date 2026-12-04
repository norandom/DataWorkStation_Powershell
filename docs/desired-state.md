# Desired state

## Managed terminal fonts

Inspect or install the declared fonts directly:

```powershell
pwsh -NoProfile -File .\scripts\Set-TerminalFontState.ps1 -Mode Test
pwsh -NoProfile -File .\scripts\Set-TerminalFontState.ps1 -Mode Ensure
```

The equivalent focused DSL command is `.\Apply-Workstation.ps1 -Mode Ensure -Module TerminalFonts`.
This installs Fira Code 6.2 and [Fixedsys Excelsior ALT 3.09.10](https://github.com/kika/fixedsys/releases/tag/v3.09.10)
per-user without elevation, verifies SHA-256 hashes, registers the fonts, and loads them into the
current Windows session. `Test` checks files and registrations without installing anything.
`Ensure` is idempotent; `Reinitialize` reinstalls the declared fonts and backs up changed files.

Select **Fixedsys Excelsior** in an application's font picker after restarting that application.
This TrueType recreation coexists with Windows' original raster Fixedsys. The ALT variant uses
`<=` for the less-than-or-equal ligature; ligatures remain an application preference. Start at
16 pixels (12 points at 96 DPI) for the intended bitmap appearance. Installation does not change
`fonts.terminalFamily` in local `config.json` or application font preferences. Upstream distributes
the font as public domain / CC0. The software-update catalog tracks the pinned release.

`Apply-Workstation.ps1` composes WinGet Configuration with focused idempotent PowerShell resources, including separately dependency-ordered Scoop and Contour Terminal paths.

## Choose scope and mode

```powershell
./Apply-Workstation.ps1 -Mode Test
./Apply-Workstation.ps1 -Mode Ensure
./Apply-Workstation.ps1 -Mode Reinitialize
```

- `Test` reports drift.
- `Ensure` installs or repairs declared state.
- `Reinitialize` rebuilds state such as managed firewall rules after preserving a backup.

Run only one declared part with `-Module`, and inspect dependency order first with `-Plan`:

```powershell
./Apply-Workstation.ps1 -Mode Test -Module Firewall
./Apply-Workstation.ps1 -Mode Test -Module Hardening -Plan
./Apply-Workstation.ps1 -Mode Test -Module WindowsFeatures,Hardening
```

`config/workstation-modules.psd1` declares the module catalog, default selection, supported modes, and dependencies. Dependencies are included automatically in topological order. `-Module All` preserves the complete default run but excludes the destructive Debloat module. See [Workstation modules and dependency order](workstation-modules.md) and [Sample outputs](sample-outputs.md).

## Debian WSL earlyoom

From the repository in the trusted Debian guest, inspect or apply the focused policy:

```sh
sh linux/earlyoom.sh Test
sudo sh linux/earlyoom.sh Ensure
```

`config/earlyoom.default` sets SIGTERM thresholds of 10% available user memory and
50% free swap, and SIGKILL thresholds of 5% and 25% free swap. Earlyoom 1.8 defines
user memory as MemAvailable + AnonPages, so these are not fixed MiB thresholds. Both conditions
must be met at each level. Infrastructure process names receive an avoidance bias,
not immunity. Container workloads remain eligible; this is a guest-wide emergency
fallback, not a substitute for container memory limits. Ensure installs Debian's
earlyoom package and enables/restarts only its service. It does not restart WSL or
Docker. Existing configuration is backed up before replacement. This is an explicit
standalone command, not part of the default workstation modules.

## Debian WSL compressed swap

From the repository directory inside trusted Debian:

```sh
sh linux/zram.sh Test
sudo sh linux/zram.sh Ensure
```

`config/workstation-zram.service` runs `linux/start-zram.sh` to provide 2 GiB
logical zram swap using LZO-RLE at priority 100, ahead of the existing 6 GiB WSL
disk swap. Compressed pages consume RAM on demand. Ensure installs and enables
the helper and service without restarting WSL or Docker. The service recreates
the device at subsequent boots. Debian's zram generator skips WSL as container
virtualization, so this service uses the kernel interface directly.
Existing active zram drift is reported without
resetting the device or swapping it off. This command is standalone and explicit.

The inspected Microsoft WSL kernel 6.18.33.2 provides zram but not zswap. This
policy uses zram plus disk swap, with no custom kernel or zswap boot arguments.
Earlyoom's free-swap percentages cover both swap devices (8 GiB logical total);
they do not measure the physical RAM occupied by compressed pages.

## Update installed systems

`update` is a separate plan-first servicing workflow. It does not replace the desired-state module
catalog: external updaters run in their own declared order, then the last stage returns to
`Apply-Workstation.ps1 -Mode Ensure` and `-Mode Test` so the current checkout remains authoritative.

```powershell
update
update -Check
update -Target Homebrew,Containers
update -Run
```

`update` prints a static plan. `update -Check` queries supported pinned upstream releases without
changing declarations or software. Only `-Run` mutates state. The complete execution covers accepted Windows software updates,
known-version unpinned WinGet applications, Scoop and its installed apps, the WSL runtime, packages
in the two `config.json` Debian distributions, declared Homebrew instances, developer Docker, rootless Podman,
and current-release reconciliation. See [Managed workstation update](workstation-update.md) for
privilege, restart, package-pin, and trust-boundary details.

The catalog also declares a runtime boundary for every module. `Inbox` is limited to Windows PowerShell 5.1 and native Windows commands, so a fresh host can reach the `PowerShell7` prerequisite without first resolving it. `Core` and `Extended` both have an explicit `PowerShell7` stage gate. The orchestrator resolves `pwsh.exe` lazily only when a modern-runtime module is dispatched, checks the standard installation path in case the current process has a stale `PATH`, and blocks every later selected stage if an earlier stage fails.

## PowerShell runtime

`.config/powershell7.winget` declares PowerShell 7.6.8 using WinGet's package version
`7.6.8.0`. Inspect and apply this focused dependency from Windows PowerShell 5.1:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Apply-Workstation.ps1 -Mode Test -Module PowerShell7
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Apply-Workstation.ps1 -Mode Ensure -Module PowerShell7
pwsh -NoProfile -Command '$PSVersionTable.PSVersion'
```

Open a new shell after the update. An MSIX installation may defer registration while
PowerShell processes are running; close those sessions normally if the old version persists.

## Native development state

`NativeDevelopment` is an Extended-stage aggregate over `MsvcBuildTools`, `CMake`,
`RustToolchain`, `JavaToolchain`, and `PowerShellProfile`. The focused modules remain runnable one
at a time. Test is observational; Ensure is explicit, and only standalone Build Tools crosses the
privileged, multi-gigabyte installation boundary. No installer restarts Windows automatically.

The managed profile exposes `msvc-activate` in both PowerShell runtimes and leaves the MSVC
environment inactive at shell startup. Invoking the command imports the current x64 MSVC environment
into that process, selects `CC=CXX=cl.exe`, and puts Microsoft `link.exe` ahead of conflicting tools.
The compiler selectors are not persisted. Independent CMake, Rust, and Java state retains its stable
user variables and paths. Versioned MSVC, SDK, and JDK paths are resolved dynamically. MinGW,
MSYS/MSYS2, Cygwin, and Git Bash are excluded.

## Automatically maintained

The optional `RazerRgb` module is excluded from default runs. It installs portable OpenRGB and
a local input-reactive helper with per-user sign-in startup. Synapse removal requires the direct
resource's explicit `-RemoveSynapse` switch. See [Optional Razer lighting](razer-rgb.md).

The declared package set, official Scoop buckets, Windows Terminal, Contour Terminal and its BlueTerm theme, Windows optional features, developer hardening profile, current-user hover-focus behavior, profiles, inline Windows sudo, firewall rules, Defender exclusions, SmartScreen baseline, WSL/pagefile limits, event-log retention, developer CLIs, PoolMon tags, and profiling tools are automatically maintained unless their skip switch is supplied.

The managed PowerShell profile removes duplicate PATH directories while preserving their first
occurrence and command precedence. This keeps repeated tool paths from overflowing CMD's 8191-character
environment-variable limit and breaking npm/npx `.cmd` launchers. Reloading profiles does not grow
PATH. If distinct entries still exceed 7500 characters, startup warns before npm/npx's temporary
PATH additions can cross CMD's limit; unique directories are never silently truncated. Reopen the
shell after deploying profiles.

The default `Packages` group also declares WizTree (`AntibodySoftware.WizTree`) and gdu (`dundee.gdu`)
for graphical and terminal disk-usage inspection. Test with
`.\Apply-Workstation.ps1 -Mode Test -Module Packages`; reconcile the package group with
`.\Apply-Workstation.ps1 -Mode Ensure -Module Packages`. Open WizTree from Start, or run
`gdu --no-delete C:\` in a new terminal to browse usage with deletion disabled. Installation does
not start a scan or remove files. WizTree's installer can request elevation.
The `PowerShellProfile` module provides the short `gdu` command for WinGet's
`gdu_windows_amd64.exe`; deploy it with `pwsh -NoProfile -File .\scripts\Set-PowerShellProfile.ps1 -Mode Ensure`.

Kondo (`tbillington.kondo`) is also in `Packages` for cleaning project dependencies and build
artifacts. Preview a selected project tree with `kondo --dry-run C:\path\to\projects`; running
`kondo C:\path\to\projects` prompts before cleanup. Installing the package performs no cleanup.

The base WinGet package DSL also installs IrfanView with its matching plug-in collection and qView.
Completed SVG flame graphs open in the smaller native qView application after headless profiling
work ends; IrfanView remains available for ordinary image viewing.

The focused default `Mpv` module installs the official Windows CI/MSVC build and merges a bounded
GPU block into the user configuration. On the detected Radeon 890M it selects `gpu-next`, Direct3D
11 rendering, and safe automatic D3D11VA decoding with software fallback. See
[GPU-accelerated media playback](media-playback.md).

The focused `Caffeine` module installs the real Zhorn Software tray utility and maintains an enabled per-user startup entry. It starts active at sign-in with no `-startoff` flag, so idle sleep is inhibited; use its tray icon to toggle or exit it. The local Contour configuration keeps touch scrollbars visible and uses accessible coral error colors; runtime terminal windows must be reopened to load those changes.

The focused `AudioSwitcher` module installs [Audio Switcher](https://audioswit.ch/er), a per-user tray utility for changing Windows playback and recording devices. The managed `audio-switcher` launcher resolves the portable WinGet package after the profile is next deployed and loaded. The module does not start the application or alter its device favorites, hotkeys, or startup preference.

`.config/git.winget` provides the focused Git prerequisite for `Git → Scoop`; `.config/powershell7.winget` provides the focused PowerShell 7 prerequisite for packages, profiles, and Contour. `config/scoop.psd1` declares the official per-user Scoop source and Main/Extras bucket repositories. Contour is independent of that package path. `config/terminal-fonts.psd1` pins the official Fira Code 6.2 archive and every installed TTF hash. `config/contour-terminal.psd1` pins the official release MSI, SHA-256, ProductCode, install path, managed user-config paths, local font preference, and a bounded graphics-compatibility gate; `config/contour.yml` is the translated BlueTerm template. Ignored `config.json` supplies the local font family, WSL selectors, storage paths, Defender exclusions, and trace retention. A focused Contour run includes `Sudo`, `PowerShell7`, and `TerminalFonts` before `ContourTerminal`, installs Fira Code per-user without UAC, removes a legacy Scoop Contour package first, installs the machine-wide MSI without restarting Windows, renders the local font into the config, and verifies that its OpenGL-backed window can render and exit cleanly. Inspect or repair it directly with `Set-ContourTerminalState.ps1`, or use `.\Apply-Workstation.ps1 -Mode Ensure -Module ContourTerminal`. See [Contour Terminal and BlueTerm](contour-terminal.md).

`.config/windows-terminal.winget` declares the stable Windows Terminal package. `config/windows-terminal.psd1` declares only the managed settings subset: PowerShell Core as the default profile, both PowerShell profiles visible, generated `NixOS` and `NixOS-AI` profiles labelled `NixOS DevOps` and `NixOS AI`, shared Blue appearance, and a visible scrollbar. `Set-WindowsTerminalState.ps1 -Mode Test` is observational and never invokes WinGet; `Ensure` backs up an existing settings file before a semantic merge and preserves unrelated profiles, actions, themes, schemes, and root properties. Reopen Terminal after changing its settings. The PowerShell profile resource continues to deploy the same component set to both `Documents\WindowsPowerShell` and `Documents\PowerShell`. Profile `Ensure` also resolves the declared native executables once and writes a generated availability cache beside each component set. Normal shell startup validates cached executable paths and performs live command discovery only for a missing or stale entry, so native commands retain precedence without rescanning the complete catalog in every session.

The profile removes both aliases and PowerShell convenience functions that shadow an available
declared Coreutils executable, so `mkdir` resolves to the native command and successful creation is
silent. PowerShell Core directory objects use a bright-cyan foreground with no ANSI background
override; native `ls` keeps its independent color configuration and the shared terminal palette is
unchanged.

The same profile provides a PowerShell-native adaptation of grml's one-line prompt and portable
daily shortcuts. The prompt shows failure status, user and host, a bounded path, optional Git
reference, and a privilege-sensitive `%` or `#`. Linux-only, insecure, destructive, and
Windows-conflicting grml aliases are excluded; in particular, `cl` remains available to MSVC.

`.config/go.winget` declares the official MSI-backed `GoLang.Go` package. The focused `Go` resource
keeps `%USERPROFILE%\go` as `GOPATH`, adds its `bin` directory to the user path, accepts an empty
`GOBIN`, and requires effective `GOTOOLCHAIN=auto`. It leaves user `GOROOT` unset so the MSI owns the
installation root. Go 1.21 and newer can select or download a compatible released toolchain from the
`go` and `toolchain` lines in `go.mod` or `go.work`; no third-party version manager is installed.
Inspect with `pwsh -NoProfile -File .\scripts\Set-GoState.ps1 -Mode Test`.

`config/malware-hashes.psd1` pins the v2.6.0 Windows amd64 asset from the project's GitHub release and its GitHub-published SHA-256. `MalwareHashes` installs it per-user into a versioned narrow directory, exposes a verified copy through the managed command bin, and smoke-tests the embedded release version. Target Sandbox plans run the bounded host invocation and map only the versioned directory read-only for the independent guest invocation. The module never launches Sandbox; launch confirmation remains part of the analysis command.

`.config/native-text-tools.winget` provides the focused native Win32 package used for PowerShell `awk` and `sed`. The resource exposes only `awk.exe` and `sed.exe` in the already managed user tool directory and verifies both with functional pipeline tests. It does not install or use Git Bash, MinGit, Cygwin, MSYS, or MSYS2. BusyBox is not Bash; its native binary contains an optional `ash`-style shell applet, but desired state does not expose or configure that shell. See [Native awk and sed for PowerShell](native-text-tools.md).

`config/windows-features.psd1` declares Hyper-V and Windows Sandbox, with Sandbox explicitly depending on Hyper-V. The resource validates missing dependencies and cycles, then applies features in topological order. Inspect that order without elevation by running `powershell -NoProfile -File .\scripts\Set-WindowsFeatureState.ps1 -Mode Plan`. `Apply-Workstation.ps1` bootstraps the inbox Windows sudo configuration before any resource invokes `sudo`. The feature resource uses inbox Windows PowerShell because the DISM module is not reliably hosted by PowerShell 7. Inspect only the elevated feature state with `sudo powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Set-WindowsFeatureState.ps1 -Mode Test`, or repair it with the same command and `-Mode Ensure`. An explicit `Reinitialize` first records the observed feature state under `state/windows-feature-snapshots/`. Enabling a feature never restarts Windows automatically; restart explicitly if the command reports that one is required. Use `-SkipWindowsFeatures` on `Apply-Workstation.ps1` to omit this resource.

`config/hardening-profiles.psd1` declares the `DeveloperBaseline` security controls. Inspect its plan without elevation with `powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Set-HardeningState.ps1 -Mode Plan`. Compare or repair the machine with the same script through `sudo` and `-Mode Test` or `-Mode Ensure`. An explicit `Reinitialize` first records the observed control state under `state/hardening-snapshots/`. The resource applies registry, SMB runtime, optional-feature, and per-adapter NetBIOS state, leaves UAC policy outside its scope, and never restarts Windows. Use `-SkipHardening` to omit it. The exact controls, rejected legacy settings, compatibility costs, and residual exposure are documented in [Windows hardening profile and attack surface](hardening.md).

Exploit Protection remains a separate hardening DSL and module. `config/exploit-protection.psd1`
pins the complete captured pre-change policy and declares `CapturedDefault` and `Recommended`
profiles. Inspect it with `powershell -NoProfile -ExecutionPolicy Bypass -File
.\scripts\Set-ExploitProtectionState.ps1 -Mode Plan`; use the focused `ExploitProtection` module to
test or apply the recommendation. The direct `-Profile CapturedDefault` command restores the system
controls changed by the recommendation. See [Windows Exploit Protection profiles](exploit-protection.md).

`config/focus-follows-mouse.psd1` declares click-to-focus as the default while retaining a 500 ms hover delay and explicitly disabling raise-on-focus for the optional enabled state. The delay matches the default in [X-Mouse Controls](https://github.com/joelpurra/xmouse-controls/blob/develop/X-Mouse%20Controls/WindowTrackingValues.cs) and avoids the unsafe instant activation that dismisses modal dialogs and taskbar flyouts while the pointer crosses another surface. X-Mouse Controls is not installed: its [source applies the same three `SystemParametersInfo` settings](https://github.com/joelpurra/xmouse-controls/blob/develop/X-Mouse%20Controls/SystemParametersInfo/Helpers.cs), so the focused PowerShell resource provides the direct equivalent without another binary or background process. Inspect the declared click-to-focus state with `pwsh -NoProfile -File .\scripts\Set-FocusFollowsMouseState.ps1 -Mode Test`, repair it with `-Mode Ensure`, or use `focus-mouse-on` and `focus-mouse-off` for explicit persistent toggles. A normal default Ensure restores click-to-focus. This resource does not require elevation. Use `-SkipFocusFollowsMouse` on `Apply-Workstation.ps1` to omit it.

Defender exclusion paths are local state under `defender.exclusions` in ignored `config.json`;
`config.sample.json` documents the portable format. Desired state refuses to guess paths when the
local file is absent.

The optional `Autopsy` forensic module is separate from the default workstation run. It depends on
the matching `SleuthKitCli` module and keeps a dedicated case/output directory plus Autopsy process
in Defender's exclusion catalog. It does not stop or remove Defender. Global protection changes use
the explicit `autopsy-defender-off` and `autopsy-defender-on` commands. See [Autopsy Windows
forensic workstation](autopsy.md).

SkillOpt 0.2.0 is installed automatically through an isolated `uv tool` environment. Desired state also enforces validation gating, mock backend defaults, no auto-adoption, no `CLAUDE.md` evolution, and no evidence log. Use `-SkipSkillOpt` to omit this resource.

The default `NixOsWsl` module installs the pinned NixOS-WSL image and activates the repository's locked system generation for Helm, kubectl, the Pulumi CLI, Git, jq, and native OpenSSH. Its read-only self-check compares the active system with the evaluated flake, verifies the deployed source manifest, checks command provenance and the restricted host-integration boundary, and content-verifies the complete local Nix store. DevOps credentials stay in its private VHD. `SharedSshConfig` links the canonical Windows `%USERPROFILE%\.ssh\config` only into ordinary trusted Debian; DevOps NixOS, AI NixOS, and Debian-MW are excluded. See [Reproducible NixOS WSL tools](nixos-wsl.md), [NixOS integrity and alteration detection](nixos-integrity.md), and [AI tools, editor, and WSL isolation](ai-tools-isolation.md).

`DeveloperEditor` maintains stable VS Code, the pinned `jx22/berg` source theme, Cline, Jupyter, Python, and GitHub Copilot extensions, and the existing local-or-Fira font selection. `OpenCodeExtensions` maintains the pinned Cream Blue theme set, selects Cobalt, and installs the verified OpenUltraCode release while merge-preserving the global OpenCode configuration. `AiTools` and `AiNixOsWsl` are separate opt-in modules for native Windows agents and the additional restricted OpenCode CLI environment. The AI-tools state command accepts a focused `-Product` selection, so OpenCode Desktop and the native CLI can be reconciled without installing every other agent. Test and Plan are observational; Ensure executes reviewed network installers and may create or restart only the selected AI distribution. See [AI tools, editor, and WSL isolation](ai-tools-isolation.md).

The `DeveloperTools` bundle uses native Windows Dagger with Docker Desktop, whose `docker-desktop` WSL distro and data disk live in `D:\Docker`. Run `pwsh -NoProfile -File scripts/Set-WindowsDaggerState.ps1 -Mode Test` to inspect it, or `-Mode Ensure` to install the checksum-pinned CLI and Windows launcher and verify the engine. Docker Desktop must be installed and running; `scripts/Set-DockerDesktopState.ps1` checks its disk location. `pwsh -NoProfile -File scripts/Invoke-Dagger.ps1 core version` checks the engine; pass `call <function>` for project CI. CLI and engine versions are pinned together in `config/developer-tools.psd1`.

The Windows `dagger.cmd` launcher works without PowerShell profiles, selects the pinned engine image on Docker Desktop explicitly, and scopes the terminal-theme workaround and runner environment to the invocation. It resolves ancestor directory junctions before starting Dagger so Windows repository files can be synced reliably. The Debian Homebrew Dagger package has been removed. `linux/developer_tools.py` now declares its absence. Legacy Debian Docker applications remain available separately; the `DeveloperDocker` module is optional and is no longer a prerequisite for Dagger.

Inspect developer Docker installation and MTU drift before applying changes:

```powershell
pwsh -NoProfile -File .\scripts\Set-DeveloperDockerState.ps1 -Mode Test
pwsh -NoProfile -File .\scripts\Set-DeveloperDockerState.ps1 -Mode Test -Json
# Apply during planned container downtime; changed MTU settings restart Docker.
pwsh -NoProfile -File .\scripts\Set-DeveloperDockerState.ps1 -Mode Ensure
```

`config/developer-docker.psd1` declares `NetworkMtu = 1280` for the developer WSL
uplink. The pyinfra deploy receives it as `DEVELOPER_DOCKER_MTU` and merges `mtu`
and `default-network-opts.bridge.com.docker.network.driver.mtu` into
`/etc/docker/daemon.json`. It preserves unrelated settings, validates the candidate
with `dockerd --validate`, and backs up an existing configuration before replacement.
Ensure runs as WSL root and restarts Docker when this configuration changes or the
default bridge has the wrong MTU. Test reports the uplink, persisted settings, and
existing bridge network MTUs; absent network MTU options are reported as Docker's
1500 default. It rejects a declared MTU larger than the uplink.

[Docker's default network options](https://docs.docker.com/reference/cli/dockerd/#default-network-options)
only affect newly created custom networks. Existing oversized custom networks remain
reported as drift until their owning Compose project or operator recreates them
during planned downtime. The resource never removes networks, containers, or volumes.
Recheck container interfaces and rerun the failing NuGet restore afterward; nested
engines can have their own network settings, so matching the outer Docker MTU alone
does not prove that the application failure is resolved.

The separate default `RootlessPodman` module creates a clean named `Debian-MW` WSL 2 distribution, bootstraps pinned pyinfra locally, and applies `linux/rootless_podman.py`. It uses Debian's Podman package as a local, rootless, daemonless engine with user-scoped overlay storage and seccomp. The Podman API socket and services remain disabled. `config.json` keeps the developer and malware distro/user selectors separate. Test with `./Apply-Workstation.ps1 -Mode Test -Module RootlessPodman`; repair with `-Mode Ensure`. This module never exports, imports, or clones the developer distro.

Migration provisions and validates Podman before stopping and removing the old Debian-MW Docker service, packages, and repository. Existing `~/.local/share/docker` and `~/.docker` data is retained and reported. Inspect it with `./scripts/Remove-LegacyDockerMwState.ps1 -Mode Test`; deletion is a separate non-default `LegacyDockerCleanup` module and requires both Ensure and `-ConfirmDestructive`.

`MalwareContainerImage` is a separate opt-in dependent module. `Test` only inspects the local image
and its embedded inventory fingerprint. `Ensure` performs the explicit networked build from the
hash-pinned container file in `Debian-MW`; no analysis command builds, downloads, or repairs the image.

`SpecDrivenDevelopment` is a separate default developer module with only the Windows `Packages`/`uv` dependency. It downloads the standalone `ears-sdd` `v1.0.0` release archive, verifies the archive and binary SHA-256 pins, installs it under `%LOCALAPPDATA%\Programs\ears-sdd`, and places a verified copy in `%USERPROFILE%\.local\bin`; it also installs the hash-verified `specify-cli==0.16.3` wheel through `uv tool` for `ears-sdd init`, and retires the pre-1.0 wheel tool. Project adoption remains an explicit `ears-sdd init --project . --integration codex` write followed by review. See [Spec-driven development](spec-driven-development.md).

`PowerShellTesting` is a focused default module that depends on PowerShell 7 and maintains exact Pester 6.1.0 under the shared per-user `Documents\WindowsPowerShell\Modules` tree. `Test` only compares the declared manifest and what PowerShell 7 and Windows PowerShell 5.1 can resolve. `Ensure` is an explicit networked, non-elevated PSResourceGet installation. Running `test-powershell` never installs or upgrades the framework. The modern lane enables Pester's bounded file-level parallel mode; the compatibility lane and files marked `#pester:no-parallel` execute sequentially.

The default `Packages` module maintains Node.js LTS and the official `pnpm.pnpm` package in one
WinGet Configuration document. Test is observational; Ensure explicitly reconciles the complete
base package set, so it may install or update other drifted packages in the same declaration.
The separate default `SafeChain` module requires Aikido's registered `pnpm` and `pnpx` wrappers in
both managed development shells:

```powershell
.\Apply-Workstation.ps1 -Mode Test -Module Packages
Get-Command pnpm,pnpx -CommandType Function | Format-List Name,Definition
pnpm safe-chain-verify
pnpx safe-chain-verify
pnpm --version
.\Apply-Workstation.ps1 -Mode Ensure -Module Packages
```

`SafeChain` is a focused default module that installs the hash-pinned Aikido Safe-Chain release in
the current Windows user and the declared trusted Debian developer distribution. It registers the
upstream PowerShell and Bash startup scripts for supported npm and Python package managers, and
tests every command in the declared wrapper inventory rather than accepting an initialization
file based on presence alone. That inventory includes `pnpm` and `pnpx`. The
resource deliberately excludes Debian-MW, NixOS, and NixOS-AI, verifies both installer and binary
hashes, and preserves an unexpected binary before repair. Inspect it with
`pwsh -NoProfile -File .\scripts\Set-SafeChainState.ps1 -Mode Test` or repair it with
`.\Apply-Workstation.ps1 -Mode Ensure -Module SafeChain`.

The opt-in `QuantResearchEnvironment` module depends on `Packages` for uv and on the managed
profile for human commands. It validates the signed per-user Positron quantitative IDE, one
hash-pinned Quarto/Pandoc installation, private TinyTeX, one installable OpenBB base, plus independently locked
overlay projects. Reconciliation is limited to declared package state and generated `.venv` or
OpenBB reference assets. For the base it also maintains an existing PyXLL Excel payload,
current-user add-in registration, and machine-local config after a local ignored license and all
preconditions pass. First install requires `-ConfirmPyXllInstall`; ordinary runs never accept
vendor terms. Notebooks, source, data, exports, credentials, and undeclared content are
not desired-state resources. Positron's first official-installer download separately requires
`-AcceptLicense`; ordinary testing is read-only and the state accepts newer signed user updates.
Quarto uses its bundled Pandoc, keeps TinyTeX off the global user PATH, and binds
`QUARTO_PYTHON` to the quant-base `.venv` so executable papers use the locked quantitative stack.
Source relocation is exposed only as an observational readiness plan;
the module cannot copy, rename, delete, or create a junction. See [Quantitative research
environment](quant-research-environment.md).

Only the stable base package is installed. SkillOpt's source checkout, global plugin, WebUI, benchmark environments, local-model stacks, and optional provider SDK extras are excluded.

## Explicit by design

Credentials, rclone mounts, code scans, packet/ETW/TTD recordings, debugger attachment, crash reproduction, process termination, AMD uProf EULA acceptance, and security protection toggles remain explicit actions.

Software removal is also explicit. `config/debloat-profiles.psd1` declares the opt-in `DeveloperMinimal` profile, which is excluded from `-Module All` and runs only when `-Module Debloat` is named. Use Test first. Ensure refuses to proceed without `-ConfirmRemoval` and writes a pre-removal inventory. See [Opt-in Windows debloat profile](debloat.md) for protected packages and rollback limits.

SkillOpt transcript harvesting, task approval, provider-backed optimization, and proposal adoption
also remain explicit. The managed wrapper provides no scheduling or automatic adoption.

MkDocs is also not a global workstation dependency. Its exact version is locked in `uv.lock` and materialized only for this repository.

## Optional Process Lasso

Process Lasso is opt-in and excluded from default `All` runs. Inspect or install it explicitly:

```powershell
.\Apply-Workstation.ps1 -Mode Ensure -Module ProcessLasso -Plan
pwsh -NoProfile -File .\scripts\Set-ProcessLassoState.ps1 -Mode Test -Json
.\Apply-Workstation.ps1 -Mode Ensure -Module ProcessLasso
```

The `BitSum.ProcessLasso` WinGet package installs machine-wide and may require elevation. The module keeps vendor defaults and existing preferences; it does not configure watchdog termination rules or activate a paid license. `Reinitialize` reapplies the package declaration without resetting preferences.

For our commercial deployment, purchase and activate a paid Process Lasso license. Bitsum requires
purchase within 30 days of commercial deployment; continued use of trial-only features such as
Process Watchdog requires Pro. Package `Test` verifies installation, not license activation.
See [Bitsum's licensing terms](https://bitsum.com/howfree/) and
[Windows workload memory limits and optional Process Lasso](workload-memory.md) for how CPU
responsiveness, xdist worker settings, and the separate 8 GiB memory service complement each other.

See [WSL memory, zram and earlyoom](wsl-memory.md) for compressed-swap accounting, thresholds and explicit configuration commands.
