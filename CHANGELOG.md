# Changelog

## Unreleased

## 4.11.0 - 2026-12-05

- Update pins: CodeQL 2.27.6, Dagger 0.21.12 (CLI and engine), `malware_hashes` 2.6.0, Quarto 1.11.9, OpenCode 2.4.4 (Desktop, Windows CLI, NixOS-AI), and capa 10.0.0 (Windows archive and container image).
- Migrate Spec Kit EARS/TDD to the 1.0.0 standalone `ears-sdd` binary; Ensure retires the 0.1.0 uv-tool wheel and installs the hash-pinned `specify-cli` separately.
- Pin PowerShell 7 to the current 7.7.0 release (7.6.8 failed Ensure as a downgrade).
- Locate machine-scoped malware-analysis tools: copy Rizin's declared install tree and resolve OpenJDK from the registry PATH after an in-run upgrade.
- Build the malware parser image without drive automount: stream exactly the fingerprinted build inputs into a private Debian-MW directory, and create the analysis user's runtime directory and working directory explicitly for systemd-less rootless Podman.
- Hold Ghidra at 12.1.2: 12.2 requires JDK 25 and BinExport cannot build for it yet. The pinned-release check now accepts two-part Ghidra tags.
- Pin BinExport to upstream `b56dea7` (2026-09-28). The previous pin crashed with a `NullPointerException` while building flow graphs for basic blocks that end in a 1-byte instruction (common in Windows PE code), which left binary diffs `partial` without graph scores. Rebuild `MalwareContainerImage`.
- Restore static container analysis, binary diffing, and evidence reading under Debian-MW's disabled drive automount without giving it any Windows path. Run streams the case into a private guest directory and validates the returned output: names, types, counts, and sizes, recorded in `output-transfer.json`. `Read-MalwareEvidence.ps1` streams a bundle of the summary, an artifact manifest, and known-schema files into the offline parser container (`evidence_ingest.py --bundle-stdin`) and writes the returned canonical documents itself. Rebuild `MalwareContainerImage` to pick up the new ingestor.
- Recreate Debian-MW's `/run/user/<uid>` from a `wsl.conf` boot command so rootless Podman survives distro restarts without systemd; RootlessPodman Test reports `RuntimeDirectoryAtBoot`.
- Retire the `thesis` quant-research overlay: no overlay is required any more (overlays under `projects` are still discovered), and `quant-notebook` defaults to the quant-base environment.
- Replace the Windows Podman machine with Docker Desktop: declare `Docker.DockerDesktop`, pin its WSL disk to `D:\Docker`, and run the pinned Dagger engine as a Docker container.
- Add `scripts/Set-DockerDesktopState.ps1` to verify the disk location, retire managed Podman launchers and contexts, and explicitly unregister the old `podman-machine-default` distro.
- Remove the Windows Podman launchers and profile `docker` wrappers; `Debian-MW` keeps its rootless Podman.
- Add `cleanup-dev` (`scripts/Invoke-DeveloperCleanup.ps1`) for plan-first, tool-native cleanup of uv, npm, npx, pnpm, Cargo, Bun, pip, Go, NuGet and Dagger caches with advisory budgets.

## 4.10.0 - 2026-10-31

- Update OpenCode Desktop and both Windows and NixOS-AI CLI declarations to 2.2.5, using the official v2 download service and `@opencode/cli` packages with refreshed integrity locks.
- Check all three OpenCode version pins together and reconcile native CLI version drift, including migration from the former `opencode-ai` package.

## 4.9.0 - 2026-10-25

- Make Contour's PowerShell, Windows PowerShell, and Command Prompt profiles start in the Windows user home even when new tabs inherit another working directory; blue-dark inherits the same PowerShell behavior.
- Preserve each WSL profile's explicit Linux home startup and document the shell-specific commands and argument-inheritance handling.
- Extend Contour regression checks for the Windows shell home-directory commands.

## 4.8.0 - 2026-10-25

- Add PowerShell, Windows PowerShell, Command Prompt, Debian, Debian-MW, NixOS DevOps, and NixOS AI to Contour's new-tab profile menu, retaining the blue-dark palette profile.
- Render WSL distribution names from local workstation configuration and keep PowerShell-only arguments out of inherited shell profiles.
- Verify profile rendering and keep the bounded Contour graphics check hidden.

## 4.7.0 - 2026-10-25

- Add one-shot memory optimization and bounded reclaim-first memory recovery, with Windows and WSL memory internals documentation.
- Add headless ArtCraft batch updates and update the managed Contour and PowerShell versions.
- Handle Windows line endings in atomic WSL file transfers.
- Remove Contour's Shift+Left/Right tab-switching shortcuts so terminal applications can receive them; keep Ctrl+Left/Right unbound for Codex and document the remaining tab shortcuts.
- Synchronize the capability baseline with the existing WSL zram and earlyoom routes.

## 4.6.0 - 2026-10-11

- Add an opt-in WinDbgMcp module that reports and reconciles the official WinDbg MCP server state: minimum MCP-capable version, resolved proxy, and the `EnableMcpServerFeature` setting with a settings backup, while leaving MCP service start, secure mode, and cross-prompt-injection mitigation to the operator.
- Add `windbg-mcp` and `tricky debug` so Windows host agents read one WinDbg session through a reviewed PowerShell MCP client instead of a per-client registration; store the untrusted debugger output as case evidence with one observation note.
- Answer WinDbg cross-prompt-injection classification with one non-interactive agent call, so protected operations keep returning output while secure mode stays on, and warn when no sampling agent resolves.
- Guard the secure-mode boundary verified against a live session: the connected server exposes 15 tools and withholds `open_dump`, `launch_process`, `stop_debugging`, and `wait_for_break`, so the route names the operator step instead of calling a tool that does not exist, and checks `get_target_state` before any command.
- Reuse the session the proxy auto-connects to instead of reconnecting it, and read the live session descriptor fields.
- Prefer a sampling client at its declared installation path, use any other working copy otherwise, and run a command-script client through the command processor.
- Answer the cross-prompt-injection classifier with its literal `=== FALSE`/`=== TRUE` contract, extracting the verdict from agent output, preferring the blocking verdict, and failing the request rather than implying "no injection" when an agent returns none.
- Extend a pending request deadline by the time the debugger spends waiting for a classification, and release the WinDbg session on every client teardown so an abandoned connection stops blocking later clients.
- Pass work-block data explicitly instead of through scope capture, and reject an empty debugger command before it reaches the server.
- Declare the verified primary classifier and the slow fallback, and warn when only the fallback resolves instead of reporting a state that implies protected operations will work. Verified end to end: two protected commands returned debugger output after classification in 11.8 and 6.3 seconds.
- Document the debugger trust boundary: no WSL distribution gains a route, and MCP proxy logs and stored output stay sensitive.

## 4.5.0 - 2026-10-04

- Add an optional Sublime Text PATH module with focused inspection and reconciliation commands.
- Start Razer keyboard lighting without a Windows Terminal window, preserve managed startup files before repair, and report launcher failures in a private log.

## 4.4.0 - 2026-09-19

- Add an early-OOM guard alongside Process Lasso: live RAM/page-file/commit readings, sustained-pressure decisions, exclusion-based application termination independent of per-process limits, cooldowns and rotated diagnostic logs.
- Add read-only early-OOM candidate inspection with private-byte ranking and exclusion counts; protect Windows, services, desktop and recovery tools.
- Add read-only guard planning, status and event queries, plus memory/crash skill guidance that distinguishes intervention from allocation denial.

## 4.3.0 - 2026-09-19

- Add opt-in Process Lasso installation with visible commercial licensing requirements, plus separate responsiveness settings that preserve user rules and disable memory trimming.
- Add optional 8 GiB Windows Job Object limits for Python/.NET process trees and selected AI hosts, with three automatic xdist workers, actual limit readback, and assignment-error reporting.
- Document Windows commit exhaustion, xdist and AI concurrency, the difference between CPU responsiveness and memory containment, and the absence of a managed Java heap limit.
- Add bounded HTTP/TLS diagnostics, credential-safe summaries, investigation notes, and evidence-first skill routing; add bounded packet-capture defaults and automatic stopping.
- Add optional Huntsman Mini reactive lighting and user sign-in startup while leaving the Basilisk mouse on Bluetooth with its lighting unmanaged; validate the pinned Windows detector configuration.
- Pin the declared PowerShell bootstrap package to 7.6.6 and synchronize module and capability coverage baselines.

## 4.2.0 - 2026-09-17

- Declare Docker MTU 1280 for the default bridge and future custom bridges in developer WSL, preserving existing daemon settings and validating configuration before replacement.
- Report uplink, daemon, and existing bridge MTU drift through the human and JSON workstation checks; identify custom networks requiring explicit recreation.
- Cover Docker configuration preservation, validation order, restart behavior, and idempotence with isolated deployment tests.
- Repair utility test-suite references and Audio Switcher feature ownership so publication governance passes; resolve only the first EARS validator on PATH.

## 4.1.0 - 2026-09-11

- Add optional native Windows AI-tool declarations for Antigravity, Cursor CLI, Grok Build, and GitHub Copilot CLI with focused human inspection and reconciliation commands.
- Resolve generic `agent` command contention by exposing Cursor as `cursor-cli`, retaining Grok's compatibility entry point, and removing only Cursor's conflicting vendor alias files after explicit reconciliation.
- Use the official Copilot Bash installer through Git for Windows and publish a per-user command shim without changing PATH.
- Add the default, non-privileged Audio Switcher tray-utility module with an explicit state command and `audio-switcher` launcher while preserving device preferences and startup behavior.

## 4.0.0 - 2026-08-28

- Add the official `pnpm.pnpm` WinGet package alongside Node.js LTS and require its declared pnpm/pnpx shell wrappers to remain under Aikido Safe-Chain.
- Restore native Coreutils `mkdir` precedence over PowerShell's convenience function and render PowerShell directory objects with a readable bright-cyan foreground instead of the default blue ANSI background.
- Add hash-pinned Cream Blue OpenCode themes with Cobalt selected by default and install the verified OpenUltraCode 0.1.3 commands, agents, skill, and plugin through a focused desired-state module.
- Add a PowerShell-native adaptation of the official grml prompt and portable daily shortcuts across Windows PowerShell 5.1 and PowerShell 7, with failure status, bounded clickable paths, Git context, and safeguards for native Coreutils and MSVC command precedence.

## 3.1.0 - 2026-08-22

- Add the official mpv Windows CI/MSVC build as a default focused module with a managed `mpv` command, Radeon 890M Direct3D 11 rendering, and safe hardware-decoder fallback.
- Unify local font, WSL, storage-path, Defender-exclusion, and trace-retention settings in ignored `config.json`; route new diagnostic captures to its trace root.
- Add plan-first Windows component/update/old-shadow cleanup and retention-aware trace cleanup while preserving Prefetch, event logs, performance caches, recovery media, and active sessions.
- Add hash-pinned Safe-Chain protection for supported npm and Python package managers on Windows and trusted Debian, with focused human commands and desired-state routing.
- Add focused OpenCode Desktop and CLI reconciliation, verified per-user release extraction, former Scoop-package migration, and OpenCode 1.18.19 declarations for Windows and NixOS-AI.
- Replace legacy security aliases with consistent noun-first firewall, Defender, SmartScreen, and SaveZone command families, including explicit firewall backup restore.
- Make click-to-focus (`focus-mouse-off`) the workstation default while retaining the source-equivalent X-Mouse Controls 500 ms delay for explicit `focus-mouse-on` use.
- Repair malware-analysis lookup of the declared `malware_hashes` install root and align WSL-role contract coverage with the central local-configuration validator.

## 3.0.0 - 2026-08-18

- Add hash-pinned Quarto with embedded Pandoc, a Quarto-private TinyTeX installation, and `QUARTO_PYTHON` bound to the reproducible quant-base uv environment for scientific publishing and DOCX output.
- Add signed, hash-pinned Positron as the opt-in quantitative IDE with read-only human/JSON status, explicit license acceptance before first download, and tolerance for newer signed user updates.
- Distinguish the generated Windows Terminal profiles as `NixOS DevOps` and `NixOS AI` while preserving their separate WSL distribution identities.
- Complete `NixOS-AI` provisioning with byte-exact source deployment, maintenance-only Homebrew compatibility, pinned nono 0.73, a current fail-closed OpenCode profile, direct bottle loading through `nix-ld`, and removal of the WSL shared mount without losing guest DNS.
- Replace instant focus-follows-mouse activation with the source-equivalent X-Mouse Controls 500 ms default and add explicit `focus-mouse-on` / `focus-mouse-off` commands.

## 2.4.0 - 2026-08-18

- Add an opt-in uv/OpenBB quantitative research environment with an installable shared base, independently locked project overlays, project-local JupyterLab, observational drift reporting, bounded generated-environment recovery, and a strictly non-mutating future Source-relocation plan.
- Extend the quant environment with exact PyXLL/Plotly/Kaleido state, a locally licensed Excel add-in using the OpenBB venv, redacted configuration reconciliation, WebView2-backed interactive plots, and a locked PyXLL-Jupyter/JupyterLab integration with one deterministic, non-duplicated PyXLL ribbon.
- Cache managed native-command availability during explicit profile reconciliation, while retaining path validation and live fallback for missing or stale entries at shell startup.
- Add isolated AI-tool and editor state with restricted NixOS WSL execution, explicit import/export boundaries, verified VS Code theme and font selection, and no credential sharing with developer or malware-analysis environments.
- Add separately selectable Windows Exploit Protection profiles with captured-policy integrity checks, plan/test/apply/reinitialize boundaries, rollback state, constraint modelling, intention precedence, shared vocabulary, complete traceability, and a pinned all-feature EARS/TDD GitHub gate.
- Add headless native CPU flame-graph export from retained ETL through Microsoft's typed TraceProcessor API, with process/time filtering, deterministic collapsed stacks and SVG output, qView integration, and safer elevated trace staging.
- Make MSVC activation explicit through `msvc-activate`, keep ordinary PowerShell sessions neutral, remove persistent `CC`/`CXX`, and select Microsoft's linker only inside the activated process without exposing Git Bash utilities.
- Add an explicitly confirmed, handle-checked, fingerprint-gated Source relocation cutover utility with same-volume backup rename, verified junction creation, and automatic rollback on failure.

## 2.3.0 - 2026-08-16

- Add the optional, hash-pinned Autopsy 4.23.1 Windows forensic GUI with complete private dependencies, namespaced helper commands, matching native Sleuth Kit 4.15.0 CLI tools, deterministic installed-file verification, and MSI repair for binary drift.
- Keep Microsoft Defender installed while exposing explicit protection controls and durable, verified Autopsy process and case-output exclusions so forensic results are not silently quarantined.
- Keep unmatched inbound traffic blocked while honoring an expert's application-listener approval on every firewall profile, with the resulting exposure and Autopsy Solr listener documented for review.

## 2.2.0 - 2026-08-16

- Add native-Windows, read-only segmented EWF verification with pre/post evidence identities, pinned tool provenance, bounded raw artifacts, and durable human/JSON reports in both supported PowerShell runtimes.
- Add an opt-in forensic package lifecycle with verified source signatures, AMD64/import policy, two-lane benign compatibility certification, candidate-only ordinary update reporting, atomic rollback, draft/no-clobber release workflows, and explicit approval/publication boundaries.

## 2.1.0 - 2026-08-16

- Add a release-pinned NixOS-WSL environment for Helm, kubectl, a separately locked current Pulumi CLI, and native OpenSSH, with locked-flake drift checks, complete Nix-store content verification, and one permission-safe SSH client configuration shared by Windows, trusted Debian, and NixOS while excluding Debian-MW.
- Document the NixOS environment lifecycle, SSH boundaries, reviewed input updates, generation rollback, alteration response, verification cost, and the exact boundary between complete immutable-store hashing and mutable WSL state.
- Expand pre-commit with non-mutating YAML, JSON, TOML, staged-file safety, Hadolint, and actionlint checks backed by direct human lint commands and explicit native dependency installation.
- Add a plan-first `update` command for Windows software servicing, WinGet, Scoop, WSL, both declared Debian distributions, managed Homebrew instances, Docker/Podman reconciliation, and final current-release drift correction.
- Add general clean-versus-target Windows Sandbox behavior commands and graph-first binary differencing through Ghidra, BinExport, and BinDiff, retaining canonical `.BinDiff` SQLite plus a separate bounded address-keyed analysis sidecar without raw/version/decompiler fallback.
- Rewrite the developer documentation around human-operable commands, representative local output, execution boundaries, and direct paths from common Windows troubleshooting tasks to the corresponding evidence tools.

## 2.0.0 - 2026-08-15

- Expand the staged workstation DSL with PowerShell 7 bootstrap gates, native development toolchains, Java, Go, Rust, CMake, MSBuild, Pester, and compatible shared profiles for Windows PowerShell 5.1 and PowerShell Core.
- Add rootless Podman and pyinfra-managed Debian WSL automation, keeping Dagger isolated to its Docker-first Linux environment.
- Add evidence-first suspicious-file analysis for binaries, Office documents, and PDFs with static tooling, Windows Sandbox detonation plans, clean-control diffs, host/guest hash comparison, and explicit execution and networking confirmations.
- Add the release-pinned `malware_hashes` command, Ghidra and related analysis tools, retained ETW/file/handle evidence, and human-readable aliases before AI routing.
- Migrate the repository to release-pinned Spec Kit with reusable EARS/TDD validation, complete requirement traceability, dependency-ordered tasks, and governance tests that prevent requirements from silently falling out of the implementation flow.
- Add strict publication gates for PowerShell lint, human and JSON Tricky routes, capability documentation, specification integrity, and reproducible MkDocs builds.

## 1.0.0 - 2026-08-14

- Add managed focus-follows-mouse behavior that explicitly preserves window Z-order.
- Convert the defensible legacy Windows hardening state into a reviewed `DeveloperBaseline` DSL, idempotent resource, and separate attack-surface documentation.
- Add a separate opt-in `DeveloperMinimal` debloat profile with protected-package checks, pre-removal snapshots, and explicit confirmation.
- Add inclusion-based workstation modules with a declarative dependency catalog, topological plans, and focused Test/Ensure execution.
- Install Contour Terminal from the hash-pinned official MSI, migrate away from the broken Scoop package, translate the BlueTerm theme, create a Desktop shortcut, and gate compliance on the active display driver and a bounded graphics launch.
- Add hash-pinned per-user Fira Code state, ignored local terminal-font selection, PowerShell 7 dependency ordering, blinking Contour cursor, vertical prompt marks, clickable working-directory links, and documented tab controls.
- Add focused Git, PowerShell 7, Scoop, Windows feature, Linux Homebrew, and Linux automation resources so optional tools are installed before dependants use them.
- Run Debian developer-package state locally through pinned pyinfra, with `.wsl-env` selecting the distribution and normal user, and install Dagger through its official Homebrew tap for future Docker-first projects.
- Add `workstation-help` / `wshelp` discovery for managed commands, aliases, and repository skills with human and JSON output.
- Improve headless WinDbg analysis with CLI symbol downloads and document the display-driver verification lesson for OpenGL/GLSL failures.
- Add MkDocs sample outputs for dependency plans, focused state tests, Contour deployment, help discovery, and `tricky ... -Json` routing.

## 0.2.0 - 2026-08-14

- Declare Hyper-V and Windows Sandbox with validated dependency ordering and idempotent test/ensure commands.
- Bootstrap Windows sudo before privileged resources and stop dependent repairs when bootstrap fails.
- Add Windows virtualization routing, operator commands, and desired-state documentation.
- Make npm and npx explicit outputs of the managed Node.js LTS package.
- Add a pinned Microsoft SkillOpt-Sleep integration with one-skill targeting, reviewed task files, held-out validation, ignored staging, and explicit adoption.
- Add repository skill validation locally and in GitHub Actions.
- Add a pinned PSScriptAnalyzer pre-commit hook and matching GitHub Actions lint workflow.
- Keep Defender exclusion paths in ignored local state and expose SSH, RDP, and HTTP application ports in the managed firewall policy.

## 0.1.0 - 2026-08-13

- Establish the Linux-style PowerShell workstation desired state.
- Add memory, event-log, crash, network, firewall, security-state, developer-tool, and profiling commands.
- Add the evidence-first Tricky case format with JSON, Markdown, and standalone HTML reports.
- Add capability-focused MkDocs documentation and separate repository-local Codex skills.
- Add reproducible GitHub Pages and tagged documentation-release workflows.
