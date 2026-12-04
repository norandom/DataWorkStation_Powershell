# Spec-driven development

The `SpecDrivenDevelopment` module installs
[`spec-kit-ears-tdd`](https://github.com/norandom/spec-kit-ears-tdd) `v1.0.0`, a standalone
`ears-sdd.exe` from its immutable GitHub release archive. The resource verifies the archive's
SHA-256 and the extracted binary's SHA-256, keeps the release in
`%LOCALAPPDATA%\Programs\ears-sdd\<version>`, and places a verified copy at
`%USERPROFILE%\.local\bin\ears-sdd.exe`. Validation has no Python or Spec Kit runtime dependency.

`ears-sdd init` registers the policy through Spec Kit's own `specify` CLI, so the module also
installs the published `specify-cli==0.16.3` wheel, hash-verified, as its own `uv tool`. Neither
tool is installed from a Git branch or checkout. `Ensure` explicitly retires the pre-1.0
`spec-kit-ears-tdd` Python-wheel `uv tool`, whose launcher used the same command path.

No elevation or UAC is required.

The state resource is compatible with both PowerShell 7 and inbox Windows PowerShell 5.1. Projects
adopted with pre-1.0 releases may still carry an `ears-sdd.ps1` launcher; it prefers the installed
`ears-sdd` command. Releases from 1.0.0 on no longer copy launchers into a project.

## Test and install the tool

Use the focused human command first:

```powershell
pwsh -NoProfile -File .\scripts\Set-SpecDrivenDevelopmentState.ps1 -Mode Test
pwsh -NoProfile -File .\scripts\Set-SpecDrivenDevelopmentState.ps1 -Mode Ensure
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\Set-SpecDrivenDevelopmentState.ps1 -Mode Test
```

The module form includes the managed `uv` package dependency automatically:

```powershell
.\Apply-Workstation.ps1 -Mode Test -Module SpecDrivenDevelopment -Plan
.\Apply-Workstation.ps1 -Mode Ensure -Module SpecDrivenDevelopment
```

Use `-SkipSpecDrivenDevelopment` only with the legacy full run. Do not combine skip switches with
explicit `-Module` selection.

## Adopt the policy in a project

Tool installation does not modify a project. Adoption writes Spec Kit commands, templates, workflow
metadata, launchers, and a project-local policy file. Run it from the target project and review the
resulting diff:

```powershell
ears-sdd init --project . --integration codex
git diff -- .agents .specify ears-sdd ears-sdd.ps1
ears-sdd doctor
```

The source remains in its standalone repository. A consuming project receives only the installed
Spec Kit artifacts and project-specific configuration.

Edit `.specify/ears-sdd.toml` for the project's production roots, test roots, and real test command.
Then use the human validator:

```powershell
ears-sdd validate --phase spec --all
ears-sdd validate --phase plan --all
ears-sdd validate --phase tasks --all
ears-sdd validate --phase final --all
ears-sdd status --phase final --all
```

Pass `--all`: Spec Kit gitignores the active-feature pointer, so a run without it may evaluate a
single feature locally (1.0.0 reports this as a `SPEC_SCOPE` warning) while CI evaluates them all.
The same command works from inbox Windows PowerShell.

For agent consumption, add `--json`. The installed Codex command is
`$speckit-ears-validate-validate`, and the gated workflow is `ears-sdd`.

## Enforced boundary

- Specifications use stable `REQ-NNN` identifiers and one EARS `shall` obligation per requirement.
- Every requirement maps to automated tests or a justified manual verification.
- Tests may name requirement IDs; production code may not contain IDs or copied requirement prose.
- Validation is read-only and does not silently execute the project's configured test command.

The final gate verifies that a real test command is declared. Run that command separately so test
execution remains visible and attributable.

## Feature governance before publication

New workstation modules and capability routes that expose state commands must reference their
dedicated feature directory. Run the observational human command directly:

```powershell
pwsh -NoProfile -File .\scripts\Test-SpecFeatureGovernance.ps1
pwsh -NoProfile -File .\scripts\Test-SpecFeatureGovernance.ps1 -Json | ConvertFrom-Json
```

The guard verifies that each non-grandfathered declaration names a normalized child of `specs/`,
that `spec.md`, `plan.md`, `tasks.md`, and `traceability.toml` exist, and that the referenced feature
passes `ears-sdd validate --feature <directory> --phase final`. It never changes the active feature
selection and ignores unrelated drafts until a catalog entry references them.

Historical modules and state routes are listed explicitly in
`config/spec-feature-governance.psd1`. Their deterministic fingerprint makes any exception-boundary
change visible in both human and JSON output. The pre-commit hook invokes this same command; it does
not use an automation-only policy path.
