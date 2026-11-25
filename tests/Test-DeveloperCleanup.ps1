#requires -Version 7.0
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidOverwritingBuiltInCmdlets', '', Justification = 'Test-local process observation mocks exercise safety without stopping real processes; removed in finally.')]
[CmdletBinding()]
param()
$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$command = Join-Path $repositoryRoot 'scripts/Invoke-DeveloperCleanup.ps1'
$artifactBase = [IO.Path]::GetFullPath($env:DEVELOPER_STORAGE_ROOT)
if ($artifactBase.TrimEnd('\') -eq [IO.Path]::GetPathRoot($artifactBase).TrimEnd('\')) { throw 'Tests require a non-root artifact directory.' }
$fixture = Join-Path $artifactBase ('PowerShell/tests/developer-cleanup-' + [guid]::NewGuid().ToString('N'))
$previous = @{}
$script:assertions = 0
function Assert-True {
    param([bool] $Condition, [string] $Message)
    $script:assertions++
    if (-not $Condition) { throw "Assertion failed: $Message" }
}
function Assert-Throws {
    param([scriptblock] $Operation, [string] $Message)
    $failed = $false
    try { & $Operation | Out-Null } catch { $failed = $true }
    Assert-True $failed $Message
}
try {
    foreach ($mapping in @{ UV_CACHE_DIR = 'uv'; CARGO_HOME = 'cargo'; CARGO_TARGET_DIR = 'cargo-target'; npm_config_cache = 'npm' }.GetEnumerator()) {
        $previous[$mapping.Key] = [Environment]::GetEnvironmentVariable($mapping.Key)
        $path = Join-Path $fixture $mapping.Value
        New-Item -ItemType Directory -Path $path -Force | Out-Null
        [Environment]::SetEnvironmentVariable($mapping.Key, $path, 'Process')
    }
    $sentinel = Join-Path $fixture 'uv/keep.txt'
    [IO.File]::WriteAllText($sentinel, 'cache')
    New-Item -ItemType Directory -Path (Join-Path $fixture 'some-project') | Out-Null
    [IO.File]::WriteAllText((Join-Path $fixture 'some-project/keep.txt'), 'project')
    $plan = & $command -Root $fixture -Target Uv -Measure -PassThru
    Assert-True ($plan.Action -eq 'Plan' -and (Test-Path $sentinel)) 'default planning does not delete cache data'
    Assert-True ($plan.Inventory.Count -eq 1 -and $plan.Inventory[0].Name -eq 'uv' -and $plan.Inventory[0].Bytes -eq 5) 'measurement includes only selected tool cache'
    Assert-True ($plan.Actions[0].Arguments -contains 'prune') 'routine uv uses native prune'
    $json = & $command -Root $fixture -Target Uv -Json | ConvertFrom-Json
    Assert-True ($json.SchemaVersion -eq 1 -and $json.Actions.Count -eq 1) 'JSON plan is parseable without human output'
    Assert-Throws { & $command -Root ([IO.Path]::GetPathRoot($fixture)) -Target Uv } 'drive roots are rejected'
    Assert-Throws { & $command -Root $fixture -Purge } 'implicit all-tool purges are rejected'

    $env:UV_CACHE_DIR = $artifactBase
    $outside = & $command -Root $fixture -Target Uv -PassThru
    Assert-True ($outside.Actions[0].Status -eq 'Blocked') 'cache paths outside the allowed root are blocked'
    $forcedOutside = & $command -Root $fixture -Target Uv -Force -PassThru
    Assert-True ($forcedOutside.Actions[0].Status -eq 'Blocked') 'Force cannot bypass the cache path boundary'
    $env:UV_CACHE_DIR = $fixture
    $rootPlan = & $command -Root $fixture -Target Uv -PassThru
    Assert-True ($rootPlan.Actions[0].Status -eq 'Blocked') 'storage root itself cannot be a cache target'
    $env:UV_CACHE_DIR = Join-Path $fixture 'uv'

    $junction = Join-Path $fixture 'linked-cache'
    New-Item -ItemType Junction -Path $junction -Target (Join-Path $fixture 'uv') | Out-Null
    $env:UV_CACHE_DIR = $junction
    $linked = & $command -Root $fixture -Target Uv -PassThru
    Assert-True ($linked.Actions[0].Status -eq 'Blocked') 'junction-backed cache targets are blocked'
    Remove-Item -LiteralPath $junction -Force
    $env:UV_CACHE_DIR = Join-Path $fixture 'uv'

    # Replace process observation only. No real cache commands are executed by these tests.
    function Get-Process { [pscustomobject]@{ ProcessName = 'uv' } }
    $busy = & $command -Root $fixture -Target Uv -PassThru
    Assert-True ($busy.Actions[0].Status -eq 'Busy') 'active tool processes block cleanup'
    $busyRun = & $command -Root $fixture -Target Uv -Run -PassThru
    Assert-True ($busyRun.Succeeded -and $busyRun.HasSkippedActions -and $busyRun.Actions[0].Status -eq 'Busy') 'busy skips return normally without claiming the action completed'
    Assert-True (Test-Path $sentinel) 'busy run preserves contents'
    $forced = & $command -Root $fixture -Target Uv -Force -Run -WhatIf -PassThru
    Assert-True ($forced.Actions[0].ForceBusyOverride -and $forced.Actions[0].Arguments -contains '--force' -and $forced.Actions[0].Arguments -contains 'prune') 'Force overrides uv busy guard and native in-use check without implying purge'
    Assert-True (Test-Path $sentinel) 'forced WhatIf does not delete data'
    function Get-Process { @() }
    $nodeFixtures = @([pscustomobject]@{ CommandLine = 'node.exe C:\apps\server.js' })
    function Get-CimInstance {
        param([string] $ClassName, [string] $Filter)
        if ($ClassName -ne 'Win32_Process' -or $Filter -ne "Name = 'node.exe'") { throw 'Unexpected process query.' }
        $nodeFixtures
    }
    $nodeServer = & $command -Root $fixture -Target Npm -PassThru
    Assert-True ($nodeServer.Actions[0].Status -eq 'Ready') "unrelated Node servers do not block npm: $($nodeServer.Actions[0].Status) $($nodeServer.Actions[0].Detail)"
    $nodeFixtures = @([pscustomobject]@{ CommandLine = 'node.exe "C:\node\npm\bin\npm-cli.js" install' })
    $nodeInstaller = & $command -Root $fixture -Target Npm -PassThru
    Assert-True ($nodeInstaller.Actions[0].Status -eq 'Busy') 'npm CLI operations still block non-forced cleanup'
    $forceNpm = & $command -Root $fixture -Target Npm -Force -PassThru
    Assert-True ($forceNpm.Actions[0].Status -eq 'Ready' -and $forceNpm.Actions[0].ForceBusyOverride) 'Force bypasses npm busy checks'
    $nodeFixtures = @([pscustomobject]@{ CommandLine = $null })
    $unknownNode = & $command -Root $fixture -Target Npm -PassThru
    Assert-True ($unknownNode.Actions[0].Status -eq 'Busy') 'unreadable Node command lines remain conservative'
    $npx = & $command -Root $fixture -Target Npx -Purge -Force -PassThru
    Assert-True ($npx.Actions[0].Path -eq (Join-Path $env:npm_config_cache '_npx') -and $npx.Actions[0].Arguments -contains 'rm' -and $npx.Actions[0].Arguments -contains '--force') 'npx purge uses its native cache removal command'
    $pnpm = & $command -Root $artifactBase -Target Pnpm -Force -PassThru
    Assert-True ($pnpm.Actions[0].ForceBusyOverride -and $pnpm.Actions[0].Arguments -notcontains '--force') 'pnpm Force bypasses wrapper guard without an unsupported native flag'
    $whatIf = & $command -Root $fixture -Target Uv -Run -WhatIf -PassThru
    Assert-True ($whatIf.Actions[0].Status -in @('WhatIf', 'Skipped') -and (Test-Path $sentinel)) 'WhatIf preserves cache data'

    $manifest = Join-Path $fixture 'some-project/Cargo.toml'
    [IO.File]::WriteAllText($manifest, "[package]`nname='cleanup-fixture'`nversion='0.1.0'`n")
    $cargo = & $command -Root $fixture -Target Cargo -Purge -CargoManifest $manifest -PassThru
    Assert-True ($cargo.Actions[0].Status -eq 'Blocked') 'Cargo rejects a directory without a build marker'
    [IO.File]::WriteAllText((Join-Path $env:CARGO_TARGET_DIR '.rustc_info.json'), '{}')
    $cargo = & $command -Root $fixture -Target Cargo -Purge -CargoManifest $manifest -PassThru
    Assert-True ($cargo.Actions[0].Path -eq $env:CARGO_TARGET_DIR) 'Cargo only selects configured global target'
    Assert-True ($cargo.Actions[0].Arguments -contains '--target-dir' -and $cargo.Actions[0].Environment.CARGO_BUILD_BUILD_DIR -eq $env:CARGO_TARGET_DIR) 'Cargo intermediate output cannot redirect cleanup'
    function Get-Process { [pscustomobject]@{ ProcessName = 'cargo' } }
    $forcedCargo = & $command -Root $fixture -Target Cargo -Purge -CargoManifest $manifest -Force -PassThru
    Assert-True ($forcedCargo.Actions[0].Status -eq 'Busy' -and -not $forcedCargo.Actions[0].ForceBusyOverride) 'Force cannot bypass Cargo active-build protection'
    $env:CARGO_TARGET_DIR = $env:CARGO_HOME
    [IO.File]::WriteAllText((Join-Path $env:CARGO_HOME '.rustc_info.json'), '{}')
    $overlap = & $command -Root $fixture -Target Cargo -Purge -CargoManifest $manifest -PassThru
    Assert-True ($overlap.Actions[0].Status -eq 'Blocked') 'Cargo home cannot be cleared as a target'
    Assert-True (Test-Path (Join-Path $fixture 'some-project/keep.txt')) 'project-specific directory remains untouched'
} finally {
    Remove-Item Function:Get-Process -ErrorAction SilentlyContinue
    Remove-Item Function:Get-CimInstance -ErrorAction SilentlyContinue
    foreach ($key in $previous.Keys) { [Environment]::SetEnvironmentVariable($key, $previous[$key], 'Process') }
    $resolvedFixture = [IO.Path]::GetFullPath($fixture)
    if (-not $resolvedFixture.StartsWith($artifactBase.TrimEnd('\') + '\PowerShell\tests\developer-cleanup-', [StringComparison]::OrdinalIgnoreCase)) { throw 'Unsafe fixture removal path.' }
    if (Test-Path -LiteralPath $resolvedFixture) { Remove-Item -LiteralPath $resolvedFixture -Recurse -Force }
}
Write-Host "Developer cleanup tests passed ($script:assertions assertions)."
