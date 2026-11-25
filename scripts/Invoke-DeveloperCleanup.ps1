#requires -Version 7.0
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('All', 'Uv', 'Npm', 'Npx', 'Pnpm', 'Cargo', 'Bun', 'Pip', 'Go', 'Nuget', 'Dagger')]
    [string[]] $Target = @('All'),
    [switch] $Run,
    [switch] $Purge,
    [switch] $Force,
    [switch] $Measure,
    [string] $Root = $env:DEVELOPER_STORAGE_ROOT,
    [string] $ConfigurationPath,
    [string] $CargoManifest,
    [switch] $Json,
    [Parameter(DontShow = $true)][switch] $PassThru
)

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
if (-not $Root) { throw 'Set DEVELOPER_STORAGE_ROOT or pass -Root.' }
if (-not $ConfigurationPath) { $ConfigurationPath = Join-Path $repositoryRoot 'config/developer-cleanup.psd1' }
$configuration = Import-PowerShellDataFile -LiteralPath $ConfigurationPath

function Assert-CleanupPath {
    param([string] $Path, [switch] $AllowRoot)
    if (-not [IO.Path]::IsPathFullyQualified($Path)) { throw "Cleanup path must be absolute: $Path" }
    $full = [IO.Path]::GetFullPath($Path).TrimEnd('\', '/')
    if ($full -eq [IO.Path]::GetPathRoot($full).TrimEnd('\', '/')) { throw 'A drive root cannot be a cleanup path.' }
    if (-not $AllowRoot -and -not $full.StartsWith($script:storageRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Cleanup path must be strictly below $script:storageRoot : $full"
    }
    $ancestor = $full
    while ($ancestor) {
        if (Test-Path -LiteralPath $ancestor) {
            if ((Get-Item -LiteralPath $ancestor -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
                throw "Cleanup paths cannot traverse junctions or symbolic links: $ancestor"
            }
        }
        $parent = Split-Path -Parent $ancestor
        if ($parent -eq $ancestor) { break }
        $ancestor = $parent
    }
    $full
}

$script:storageRoot = Assert-CleanupPath -Path $Root -AllowRoot
if (-not (Test-Path -LiteralPath $script:storageRoot -PathType Container)) { throw "Storage root does not exist: $script:storageRoot" }
if ($Purge -and $Target -contains 'All') { throw '-Purge requires explicit -Target values; it cannot be combined with All.' }

function Get-CleanupSize {
    param([string] $Path, [string] $BudgetName)
    $bytes = 0L; $files = 0L; $links = 0; $errors = 0
    $pending = [Collections.Generic.Stack[string]]::new()
    $item = Get-Item -LiteralPath $Path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { $links++ }
    elseif ($item.PSIsContainer) { $pending.Push($item.FullName) }
    else { $bytes = $item.Length; $files++ }
    while ($pending.Count) {
        try {
            foreach ($entry in [IO.DirectoryInfo]::new($pending.Pop()).EnumerateFileSystemInfos()) {
                if ($entry.Attributes -band [IO.FileAttributes]::ReparsePoint) { $links++; continue }
                if ($entry.Attributes -band [IO.FileAttributes]::Directory) { $pending.Push($entry.FullName) }
                else { $bytes += $entry.Length; $files++ }
            }
        } catch { $errors++ }
    }
    $budget = $configuration.BudgetsGiB[$BudgetName]
    [pscustomobject]@{
        Name = $item.Name; Path = $Path; Bytes = $bytes; GiB = [math]::Round($bytes / 1GB, 3)
        BudgetGiB = $budget; OverBudget = ($null -ne $budget -and $bytes -gt $budget * 1GB)
        Files = $files; SkippedLinks = $links; Errors = $errors
    }
}

function Get-CachePath {
    param([string] $Variable, [string] $Fallback)
    $value = if ($Variable) { [Environment]::GetEnvironmentVariable($Variable) }
    if (-not $value) { $value = Join-Path $script:storageRoot $Fallback }
    Assert-CleanupPath -Path $value
}

function Invoke-CleanupNative {
    param([string] $Executable, [string[]] $Arguments)
    Push-Location -LiteralPath $repositoryRoot
    try {
        $output = @(& $Executable @Arguments 2>&1)
        if ($LASTEXITCODE -ne 0) { throw "$Executable exited with $LASTEXITCODE : $($output -join [Environment]::NewLine)" }
    } finally { Pop-Location }
    $output | ForEach-Object { "$_" }
}

function Get-DaggerAvailability {
    # Inspection never launches an engine, pulls an image, or starts Docker Desktop.
    $tools = Import-PowerShellDataFile (Join-Path $repositoryRoot 'config/developer-tools.psd1')
    $pin = $tools.Dagger
    $docker = Join-Path $env:LOCALAPPDATA 'Programs/DockerDesktop/resources/bin/docker.exe'
    if (-not (Test-Path -LiteralPath $docker)) { throw 'Docker Desktop is not installed.' }
    if ($env:DOCKER_HOST -or $env:DOCKER_CONTEXT) { throw 'Clear Docker connection overrides before Dagger cleanup.' }
    $context = (Invoke-CleanupNative $docker @('context', 'show')) -join ''
    if ($context -ne $tools.DockerDesktop.Context) { throw "The Docker Desktop context ($($tools.DockerDesktop.Context)) must be current." }
    $containers = Invoke-CleanupNative $docker @('ps', '--format', 'json') | ForEach-Object { $_ | ConvertFrom-Json }
    $engine = @($containers | Where-Object { $_.Image -eq $pin.EngineImage -and $_.Names -eq "dagger-engine-v$($pin.Version)" })
    if ($engine.Count -ne 1) { throw 'The pinned Dagger engine is not already running; cleanup will not start it.' }
    $pin.EngineImage
}

function Get-CleanupBusyProcess {
    param([string] $Tool, [string[]] $Names, [string] $CachePath)
    Get-Process -ErrorAction Stop | Where-Object { $_.ProcessName -in $Names -and $_.ProcessName -ne 'node' } | Select-Object -ExpandProperty ProcessName -Unique
    if ($Names -notcontains 'node') { return }
    # A Node runtime is not necessarily a package manager. Keep unknown command lines conservative.
    foreach ($process in Get-CimInstance Win32_Process -Filter "Name = 'node.exe'" -ErrorAction Stop) {
        $line = [string]$process.CommandLine
        $managerPattern = if ($Tool -eq 'Pnpm') { '(?i)(?:^|[\\/\s"])pnpm(?:\.(?:c?js|mjs|exe))?(?:$|[\s"])' } else { '(?i)(?:^|[\\/\s"])(?:npm|npx)(?:-cli\.js|\.exe|\.cjs)?(?:$|[\s"])' }
        if (-not $line -or $line -match $managerPattern -or $line.Replace('/', '\').IndexOf($CachePath.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            'node'; break
        }
    }
}

$selected = if ($Target -contains 'All') { @('Uv', 'Npm', 'Npx', 'Pnpm', 'Cargo', 'Bun', 'Pip', 'Go', 'Nuget', 'Dagger') } else { @($Target | Select-Object -Unique) }
$actions = foreach ($name in $selected) {
    $path = $null; $executable = $null; $arguments = @(); $reason = ''; $busyNames = @(); $environment = @{}
    try {
        switch ($name) {
            Uv {
                $path = Get-CachePath UV_CACHE_DIR uv; $executable = 'uv.exe'; $busyNames = @('uv')
                $arguments = @('cache', $(if ($Purge) { 'clean' } else { 'prune' }), '--cache-dir', $path)
                if ($Force) { $arguments += '--force' }
            }
            Npm {
                $path = Get-CachePath npm_config_cache npm; $executable = 'npm.cmd'; $busyNames = @('node', 'npm')
                $arguments = @('--cache', $path, 'cache', $(if ($Purge) { 'clean' } else { 'verify' }))
                if ($Purge) { $arguments += '--force' }
            }
            Pnpm {
                $path = Get-CachePath '' pnpm; $executable = 'pnpm.exe'; $busyNames = @('node', 'pnpm')
                $pnpmCommand = Get-Command pnpm.exe -CommandType Application -ErrorAction SilentlyContinue
                if ($pnpmCommand) {
                    $configuredStore = (Invoke-CleanupNative $pnpmCommand.Source @('config', 'get', 'store-dir')) -join ''
                    if ($configuredStore -and $configuredStore -notin @('undefined', 'null')) { $path = Assert-CleanupPath $configuredStore }
                    else { throw 'Configure an explicit pnpm store-dir below the storage root before cleanup.' }
                }
                $arguments = @('--store-dir', $path, 'store', 'prune')
                if ($Purge) { $reason = 'pnpm supports unreferenced-store pruning here, not a full purge. Use routine mode.' }
            }
            Npx {
                $npmCache = Get-CachePath npm_config_cache npm
                $path = Assert-CleanupPath (Join-Path $npmCache '_npx'); $executable = 'npm.cmd'; $busyNames = @('node', 'npm', 'npx')
                $arguments = @('--cache', $npmCache, 'cache', 'npx', 'rm', '--force')
                if (-not $Purge) { $reason = 'Full npx cache purge only; select -Target Npx -Purge.' }
            }
            Cargo {
                $path = Get-CachePath CARGO_HOME cargo; $executable = 'cargo.exe'; $busyNames = @('cargo', 'rustc', 'cargo-nextest', 'rust-analyzer', 'cargo-mutants')
                if ($Purge -and $CargoManifest) {
                    $path = Get-CachePath CARGO_TARGET_DIR cargo-target
                    $cargoHome = Get-CachePath CARGO_HOME cargo
                    if ($path -eq $cargoHome -or $path.StartsWith($cargoHome + '\', [StringComparison]::OrdinalIgnoreCase) -or $cargoHome.StartsWith($path + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Cargo home and target must not overlap.' }
                    # A target must look like Cargo output, never Cargo home or an arbitrary project tree.
                    if (-not (Test-Path -LiteralPath (Join-Path $path '.rustc_info.json') -PathType Leaf)) { throw 'Cargo target must contain .rustc_info.json.' }
                    foreach ($protected in @('cargo', 'uv', 'npm', 'pnpm', 'bun', 'pip', 'Temp', 'archived-temp', 'tools', 'ci-evidence', 'acl-backups')) {
                        $protectedPath = Join-Path $script:storageRoot $protected
                        if ($path -eq $protectedPath -or $path.StartsWith($protectedPath + '\', [StringComparison]::OrdinalIgnoreCase)) { throw "Protected Cargo cleanup path: $path" }
                    }
                    $manifest = (Resolve-Path -LiteralPath $CargoManifest).Path
                    if ([IO.Path]::GetFileName($manifest) -ne 'Cargo.toml') { throw 'Cargo manifest must be a Cargo.toml file.' }
                    $arguments = @('clean', '--manifest-path', $manifest, '--target-dir', $path)
                    # Prevent a global build-dir override from redirecting clean outside the reviewed target.
                    $arguments += @('--config', ('build.build-dir="' + $path.Replace('\', '/') + '"'))
                    $environment.CARGO_BUILD_BUILD_DIR = $path
                } else { $reason = 'Cargo download GC is automatic. Clearing the global CARGO_TARGET_DIR requires -Target Cargo -Purge -CargoManifest <Cargo.toml>; Cargo home/bin is preserved.' }
            }
            Bun {
                $path = Get-CachePath BUN_INSTALL_CACHE_DIR bun; $executable = 'bun.exe'; $busyNames = @('bun')
                $arguments = @('pm', 'cache', 'rm'); $environment.BUN_INSTALL_CACHE_DIR = $path
                if (-not $Purge) { $reason = 'Full cache purge only; select -Target Bun -Purge.' }
            }
            Pip {
                $path = Get-CachePath PIP_CACHE_DIR pip; $executable = 'pip.exe'; $busyNames = @('pip', 'python', 'pythonw')
                $arguments = @('--cache-dir', $path, 'cache', 'purge')
                if (-not $Purge) { $reason = 'Full cache purge only; select -Target Pip -Purge.' }
            }
            Go {
                $path = Get-CachePath GOCACHE go-build; $executable = 'go.exe'; $busyNames = @('go', 'compile', 'link')
                $arguments = @('clean', '-cache'); $environment.GOCACHE = $path
                if (-not $Purge) { $reason = 'Go ages build cache automatically. -Target Go -Purge clears build cache; module downloads are retained.' }
            }
            Nuget {
                $path = Get-CachePath NUGET_PACKAGES 'nuget/packages'; $executable = 'dotnet.exe'; $busyNames = @('dotnet', 'MSBuild', 'devenv')
                $arguments = @('nuget', 'locals', 'global-packages', '--clear'); $environment.NUGET_PACKAGES = $path
                if (-not $Purge) { $reason = 'Full global-packages purge only; select -Target Nuget -Purge.' }
            }
            Dagger {
                $path = Get-DaggerAvailability; $executable = 'pwsh.exe'
                $arguments = @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'Invoke-Dagger.ps1'), '--silent', 'core', 'engine', 'local-cache', 'prune')
                if (-not $Purge) {
                    foreach ($pair in @(@('max-used-space', 'MaxUsedSpace'), @('target-space', 'TargetSpace'), @('reserved-space', 'ReservedSpace'), @('min-free-space', 'MinFreeSpace'))) {
                        $limit = [string]$configuration.Dagger[$pair[1]]
                        if ($limit -notmatch '^\d+(\.\d+)?(B|KB|MB|GB|TB|KiB|MiB|GiB|TiB|%)$' -or $limit -match '^0+(\.0+)?\D') { throw "Invalid Dagger size target $($pair[1]): $limit" }
                        $arguments += @(('--' + $pair[0]), $limit)
                    }
                }
                $busyNames = @('dagger')
            }
        }
        $command = Get-Command $executable -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $command -and -not $reason) { $reason = "Executable unavailable: $executable" }
        $forceBusyOverride = [bool]($Force -and $name -in @('Uv', 'Npm', 'Npx', 'Pnpm'))
        $busy = if ($forceBusyOverride) { @() } else { @(Get-CleanupBusyProcess $name $busyNames $path) }
        $status = if ($reason) { 'Skipped' } elseif ($busy.Count) { $reason = 'Processes running: ' + ($busy -join ', '); 'Busy' } else { 'Ready' }
        [pscustomobject]@{ Target = $name; Path = $path; Status = $status; Detail = $reason; Executable = $(if ($command) { $command.Source } else { $executable }); Arguments = $arguments; Environment = $environment; BusyNames = $busyNames; ForceBusyOverride = $forceBusyOverride; Output = @() }
    } catch {
        [pscustomobject]@{ Target = $name; Path = $path; Status = 'Blocked'; Detail = $_.Exception.Message; Executable = $executable; Arguments = $arguments; Environment = @{}; BusyNames = @(); Output = @() }
    }
}

$inventory = @()
if ($Measure) {
    $measurePaths = @($actions | Where-Object { $_.Target -ne 'Dagger' -and $_.Path -and $_.Status -ne 'Blocked' } | ForEach-Object {
        $budgetName = if ($_.Target -eq 'Go') { 'go-build' } elseif ($_.Target -eq 'Cargo' -and $Purge -and $CargoManifest) { 'cargo-target' } else { $_.Target.ToLowerInvariant() }
        [pscustomobject]@{ Path = $_.Path; BudgetName = $budgetName }
    })
    if ($selected -contains 'Cargo') { $measurePaths += [pscustomobject]@{ Path = (Get-CachePath CARGO_TARGET_DIR cargo-target); BudgetName = 'cargo-target' } }
    $inventory = @(foreach ($cache in $measurePaths | Sort-Object Path -Unique) {
        if (-not (Test-Path -LiteralPath $cache.Path)) { continue }
        if (-not $Json -and -not $PassThru) { Write-Host "Measuring $($cache.Path)..." }
        Get-CleanupSize $cache.Path $cache.BudgetName
    }) | Sort-Object Bytes -Descending
    $daggerAction = $actions | Where-Object { $_.Target -eq 'Dagger' -and $_.Status -eq 'Ready' }
    if ($daggerAction) {
        try {
            $queryArguments = @('-NoProfile', '-File', (Join-Path $PSScriptRoot 'Invoke-Dagger.ps1'), '--silent', 'core', 'engine', 'local-cache', 'entry-set', 'disk-space-bytes')
            $bytes = [long]((Invoke-CleanupNative $daggerAction.Executable $queryArguments) -join '').Trim()
            $inventory += [pscustomobject]@{ Name = 'Dagger'; Path = $daggerAction.Path; Bytes = $bytes; GiB = [math]::Round($bytes / 1GB, 3); BudgetGiB = $null; OverBudget = $null; Files = $null; SkippedLinks = 0; Errors = 0 }
        } catch { $daggerAction.Detail = 'Cache measurement unavailable: ' + $_.Exception.Message }
    }
}
if ($Run) {
    Push-Location -LiteralPath $repositoryRoot
    try {
        foreach ($action in $actions) {
            if ($action.Status -ne 'Ready') { continue }
            if (-not $PSCmdlet.ShouldProcess($action.Path, "$($action.Target) cache cleanup")) { $action.Status = 'WhatIf'; continue }
            $previous = @{}
            try {
                # Recheck just before mutation unless explicitly overridden for supported package caches.
                if (-not $action.ForceBusyOverride -and @(Get-CleanupBusyProcess $action.Target $action.BusyNames $action.Path).Count) {
                    $action.Status = 'Busy'; $action.Detail = 'A related process started after planning; retry when idle.'; continue
                }
                if ($action.Target -eq 'Dagger') { $null = Get-DaggerAvailability }
                else { $null = Assert-CleanupPath $action.Path }
                foreach ($key in $action.Environment.Keys) {
                    $previous[$key] = [Environment]::GetEnvironmentVariable($key)
                    [Environment]::SetEnvironmentVariable($key, $action.Environment[$key], 'Process')
                }
                $action.Output = @(Invoke-CleanupNative $action.Executable $action.Arguments)
                $action.Status = 'Completed'
            } catch { $action.Status = 'Failed'; $action.Detail = $_.Exception.Message }
            finally { foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key], 'Process') } }
        }
    } finally { Pop-Location }
}
$result = [pscustomobject]@{
    SchemaVersion = 1; Action = $(if ($Run) { 'Run' } else { 'Plan' }); Root = $script:storageRoot
    Purge = [bool]$Purge; Force = [bool]$Force; Inventory = @($inventory); Actions = @($actions); DaggerLimits = $configuration.Dagger
    Succeeded = (@($actions | Where-Object Status -In @('Failed', 'Blocked')).Count -eq 0)
    HasSkippedActions = (@($actions | Where-Object Status -In @('Busy', 'Skipped', 'WhatIf')).Count -gt 0)
    Note = 'Budgets are advisory; sizes are logical bytes, may count hard links more than once, and are not reclaimable-space estimates. Temp, history, backups, evidence, tools and unselected build trees are preserved. Dagger cache lives inside the Docker Desktop data disk; VHD compaction is separate.'
}
if ($PassThru) { $result }
elseif ($Json) { $result | ConvertTo-Json -Depth 8 }
else {
    Write-Host "Developer cleanup $($result.Action): $script:storageRoot"
    if ($Measure) { $inventory | Format-Table Name, GiB, BudgetGiB, OverBudget, SkippedLinks, Errors -AutoSize }
    $actions | Format-Table Target, Status, Path, Detail -Wrap
    Write-Host $result.Note
    if (-not $Run) { Write-Host 'No cleanup performed. Select targets and add -Run to execute; -Purge opts into full cache clearing.' }
}
if ($Run -and -not $result.Succeeded) { throw 'Cleanup encountered errors. Review Blocked and Failed actions; other actions may have completed.' }
