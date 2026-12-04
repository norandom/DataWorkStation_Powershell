[CmdletBinding()]
param(
    [ValidateSet('Test', 'Ensure', 'Reinitialize')]
    [string] $Mode = 'Ensure'
)

# Spec Kit EARS/TDD: the pinned standalone ears-sdd release binary plus the upstream specify CLI
# that `ears-sdd init` drives. Test is read-only and must run in Windows PowerShell 5.1 too.
$ErrorActionPreference = 'Stop'
$configuration = Import-PowerShellDataFile (Join-Path $PSScriptRoot '..\config\spec-driven-development.psd1')
$uv = (Get-Command uv.exe -CommandType Application -ErrorAction Stop).Source
$downloadDirectory = Join-Path $env:LOCALAPPDATA 'PowerShellWorkstation\downloads'
$archive = Join-Path $downloadDirectory "ears-sdd-$($configuration.Version)-$(Split-Path -Leaf $configuration.Url)"
$specifyWheel = Join-Path $downloadDirectory (Split-Path -Leaf $configuration.SpecifyCliUrl)
$installRoot = [Environment]::ExpandEnvironmentVariables($configuration.InstallRoot)
$installDirectory = Join-Path $installRoot $configuration.Version
$releaseExecutable = Join-Path $installDirectory $configuration.Executable
$commandDirectory = [Environment]::ExpandEnvironmentVariables($configuration.CommandDirectory)
$commandExecutable = Join-Path $commandDirectory $configuration.Executable
$expectedHash = $configuration.ExecutableSha256.ToLowerInvariant()

function Get-FileSha256 {
    param([string] $Path)
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function Get-UvToolList {
    $list = & $uv tool list --show-version-specifiers 2>$null | Out-String
    if ($LASTEXITCODE -ne 0) { return $null }
    $list
}

function Test-UvToolInstalled {
    param([string] $ToolList, [string] $Name)
    $ToolList -match ('(?m)^{0}\s+v' -f [regex]::Escape($Name))
}

function Get-SpecifyCliVersion {
    $toolRoot = (& $uv tool dir 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or -not $toolRoot) { return $null }

    $toolEnvironment = Join-Path $toolRoot $configuration.SpecifyCliPackage
    $python = @(
        (Join-Path $toolEnvironment 'Scripts\python.exe')
        (Join-Path $toolEnvironment 'bin\python')
    ) | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } | Select-Object -First 1
    if (-not $python) { return $null }

    $pythonCode = "import importlib.metadata as metadata; print(metadata.version('specify-cli'))"
    $version = (& $python -c $pythonCode 2>$null | Out-String).Trim()
    if ($LASTEXITCODE -ne 0 -or -not $version) { return $null }
    $version
}

function Test-UserPathEntry {
    param([string] $Entry)
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    @($userPath -split ';' | Where-Object { $_.TrimEnd('\') -ieq $Entry.TrimEnd('\') }).Count -gt 0
}

function Get-SpecDrivenDevelopmentState {
    $toolList = Get-UvToolList
    $legacyInstalled = $null -eq $toolList -or (Test-UvToolInstalled -ToolList $toolList -Name $configuration.LegacyUvTool)

    $packageOk = (Get-FileSha256 -Path $releaseExecutable) -eq $expectedHash

    # The command must resolve to the verified copy and report the pinned release.
    $command = Get-Command $configuration.Executable -CommandType Application -ErrorAction Ignore | Select-Object -First 1
    $commandOk = $false
    if ($command -and $command.Source -ieq $commandExecutable -and (Get-FileSha256 -Path $commandExecutable) -eq $expectedHash) {
        $version = & $command.Source --version 2>$null | Out-String
        $commandOk = $LASTEXITCODE -eq 0 -and $version.Trim() -eq "ears-sdd $($configuration.Version)"
    }

    $specifyCliVersion = Get-SpecifyCliVersion
    $specifyCliOk = $specifyCliVersion -eq $configuration.SpecifyCliVersion

    @(
        [pscustomobject]@{
            Resource = 'SpecKitEarsTddPackage'
            State = if ($packageOk) { 'compliant' } else { 'drift detected' }
            Detail = "release $($configuration.ReleaseTag); $releaseExecutable"
        }
        [pscustomobject]@{
            Resource = 'SpecifyCliDependency'
            State = if ($specifyCliOk) { 'compliant' } else { 'drift detected' }
            Detail = if ($specifyCliVersion) { "$specifyCliVersion installed; $($configuration.SpecifyCliVersion) required" } else { "$($configuration.SpecifyCliVersion) required" }
        }
        [pscustomobject]@{
            Resource = 'EarsSddCommand'
            State = if ($commandOk -and (Test-UserPathEntry -Entry $commandDirectory)) { 'compliant' } else { 'drift detected' }
            Detail = if ($command) { $command.Source } else { $commandExecutable }
        }
        [pscustomobject]@{
            Resource = 'LegacyWheelRetired'
            State = if ($legacyInstalled) { 'drift detected' } else { 'compliant' }
            Detail = "uv tool $($configuration.LegacyUvTool) (pre-1.0 Python wheel)"
        }
    )
}

function Save-VerifiedDownload {
    param([string] $Url, [string] $Path, [string] $Sha256, [string] $Label)
    New-Item -ItemType Directory -Path $downloadDirectory -Force | Out-Null
    if ($Mode -eq 'Reinitialize' -or (Get-FileSha256 -Path $Path) -ne $Sha256.ToLowerInvariant()) {
        & curl.exe --fail --location --silent --show-error --retry 3 --output $Path $Url
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
            throw "$Label download failed: $LASTEXITCODE"
        }
    }
    $actualHash = Get-FileSha256 -Path $Path
    if ($actualHash -ne $Sha256.ToLowerInvariant()) { throw "$Label hash mismatch: $actualHash" }
}

function Install-EarsSddRelease {
    Save-VerifiedDownload -Url $configuration.Url -Path $archive -Sha256 $configuration.Sha256 -Label 'Spec Kit EARS/TDD release archive'
    $staging = Join-Path $downloadDirectory "ears-sdd-$([guid]::NewGuid().ToString('N'))"
    try {
        Expand-Archive -LiteralPath $archive -DestinationPath $staging -Force
        $extracted = Join-Path $staging $configuration.Executable
        $extractedHash = Get-FileSha256 -Path $extracted
        if ($extractedHash -ne $expectedHash) { throw "Extracted $($configuration.Executable) hash mismatch: $extractedHash" }
        New-Item -ItemType Directory -Path $installDirectory -Force | Out-Null
        Copy-Item -LiteralPath $extracted -Destination $releaseExecutable -Force
        foreach ($name in 'LICENSE', 'README.md') {
            $file = Join-Path $staging $name
            if (Test-Path -LiteralPath $file) { Copy-Item -LiteralPath $file -Destination $installDirectory -Force }
        }
    } finally {
        Remove-Item -LiteralPath $staging -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Test-ManagedCommandCopy {
    # A command copy is ours when it matches any release binary under the managed install root.
    $commandHash = Get-FileSha256 -Path $commandExecutable
    if (-not $commandHash) { return $true }
    foreach ($candidate in @(Get-ChildItem -LiteralPath $installRoot -Directory -ErrorAction SilentlyContinue)) {
        if ((Get-FileSha256 -Path (Join-Path $candidate.FullName $configuration.Executable)) -eq $commandHash) { return $true }
    }
    $false
}

$state = @(Get-SpecDrivenDevelopmentState)
if ($Mode -eq 'Test') {
    $state | Format-Table -AutoSize | Out-Host
    if ($state.State -contains 'drift detected') { exit 1 }
    exit 0
}

# Retire the pre-1.0 wheel first: uninstalling it removes its uv trampoline at the same command path.
$toolList = Get-UvToolList
if ($null -eq $toolList) { throw 'uv tool list failed.' }
if (Test-UvToolInstalled -ToolList $toolList -Name $configuration.LegacyUvTool) {
    & $uv tool uninstall $configuration.LegacyUvTool
    if ($LASTEXITCODE -ne 0) { throw "uv failed to retire the legacy $($configuration.LegacyUvTool) tool: $LASTEXITCODE" }
    Write-Host "Retired the pre-1.0 $($configuration.LegacyUvTool) uv tool."
}

if ($Mode -eq 'Reinitialize' -or ($state | Where-Object Resource -eq 'SpecifyCliDependency').State -ne 'compliant') {
    Save-VerifiedDownload -Url $configuration.SpecifyCliUrl -Path $specifyWheel -Sha256 $configuration.SpecifyCliSha256 -Label 'specify-cli wheel'
    & $uv tool install --force $specifyWheel
    if ($LASTEXITCODE -ne 0) { throw "uv failed to install specify-cli: $LASTEXITCODE" }
}

if ($Mode -eq 'Reinitialize' -or (Get-FileSha256 -Path $releaseExecutable) -ne $expectedHash) {
    Install-EarsSddRelease
}
if ((Get-FileSha256 -Path $commandExecutable) -ne $expectedHash) {
    if (-not (Test-ManagedCommandCopy)) {
        throw "Refusing to replace an unrecognized $commandExecutable. Remove it, then rerun Ensure."
    }
    New-Item -ItemType Directory -Path $commandDirectory -Force | Out-Null
    Copy-Item -LiteralPath $releaseExecutable -Destination $commandExecutable -Force
}
if (-not (Test-UserPathEntry -Entry $commandDirectory)) {
    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    [Environment]::SetEnvironmentVariable('Path', (@($userPath.TrimEnd(';'), $commandDirectory) -join ';'), 'User')
}
if (@($env:Path -split ';' | Where-Object { $_.TrimEnd('\') -ieq $commandDirectory.TrimEnd('\') }).Count -eq 0) {
    $env:Path = "$commandDirectory;$env:Path"
}

$finalState = @(Get-SpecDrivenDevelopmentState)
$finalState | Format-Table -AutoSize | Out-Host
if ($finalState.State -contains 'drift detected') {
    throw 'Spec-driven development tools did not reach the requested state.'
}

Write-Host "Spec-driven development state '$Mode' completed successfully."
