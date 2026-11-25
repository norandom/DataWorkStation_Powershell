[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repositoryRoot = Split-Path -Parent $PSScriptRoot
$script:assertions = 0
function Assert-True { param([bool] $Condition, [string] $Message); $script:assertions++; if (-not $Condition) { throw "Assertion failed: $Message" } }

foreach ($path in @('config/developer-docker.psd1', 'linux/developer_docker.py', 'scripts/Set-DeveloperDockerState.ps1')) {
    Assert-True (Test-Path (Join-Path $repositoryRoot $path)) "$path exists"
}
$deploy = Get-Content (Join-Path $repositoryRoot 'linux/developer_docker.py') -Raw
Assert-True ($deploy -match 'docker\.service') 'developer daemon is managed'
Assert-True ($deploy -match 'running=True') 'developer daemon remains running'
Assert-True ($deploy -match 'groups=\["docker"\]') 'selected developer user is declared'
Assert-True ($deploy -match 'developer-docker\.managed') 'pyinfra adoption is recorded without migrating Docker data'
$catalog = Import-PowerShellDataFile (Join-Path $repositoryRoot 'config/workstation-modules.psd1')
$developerDocker = @($catalog.Modules | Where-Object Name -eq 'DeveloperDocker')
$developerTools = @($catalog.Modules | Where-Object Name -eq 'DeveloperTools')
Assert-True ($developerDocker.Count -eq 1) 'DeveloperDocker module exists once'
Assert-True ($developerDocker[0].DependsOn -contains 'LinuxAutomation') 'pyinfra precedes developer Docker'
Assert-True ($developerTools[0].DependsOn -notcontains 'DeveloperDocker') 'Dagger no longer requires Debian Docker'
$state = Get-Content (Join-Path $repositoryRoot 'scripts\Set-DeveloperDockerState.ps1') -Raw
Assert-True ($state -match '--user root -- env') 'privileged pyinfra state runs as WSL root without changing user sudo policy'
$aliases = Get-Content (Join-Path $repositoryRoot 'profile\Aliases.ps1') -Raw
Assert-True ($aliases -match 'function global:wsl-dev') 'the developer WSL boundary has an explicit human command'
Assert-True ($aliases -notmatch 'function global:docker(-compose)? \{' -and $aliases -notmatch '(?i)podman\.exe|Invoke-Podman') 'the ordinary Docker command resolves to the Docker Desktop CLI, not a Podman wrapper'
$tools = Import-PowerShellDataFile (Join-Path $repositoryRoot 'config/developer-tools.psd1')
Assert-True ($tools.DockerDesktop.WslDistroDir -match '^[A-Z]:\\.+' -and $tools.DockerDesktop.RetiredWslDistributions -contains 'podman-machine-default') 'Docker Desktop WSL disk is pinned below a drive root and Podman machine is retired'
$dagger = Get-Content (Join-Path $repositoryRoot 'scripts\Invoke-Dagger.ps1') -Raw
Assert-True ($dagger -match 'docker-image://' -and $dagger -notmatch '(?i)podman') 'Windows Dagger runs its pinned engine on Docker Desktop'
$winget = Get-Content (Join-Path $repositoryRoot '.config\configuration.winget') -Raw
Assert-True ($winget -match 'Docker\.DockerDesktop' -and $winget -notmatch 'RedHat\.Podman') 'Windows packages declare Docker Desktop instead of Podman'
Assert-True ($aliases -notmatch 'function global:docker \{[^}]*wsl-mw') 'the ordinary Docker command never routes through the malware WSL boundary'
Write-Host "Developer Docker state tests passed ($script:assertions assertions)."
