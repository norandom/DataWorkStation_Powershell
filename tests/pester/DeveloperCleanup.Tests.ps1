BeforeAll {
    $repositoryRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $script:contract = Join-Path $repositoryRoot 'tests/Test-DeveloperCleanup.ps1'
}
Describe 'Developer tool cache cleanup' {
    It 'preserves data by default and enforces cleanup boundaries' {
        $output = @(& pwsh.exe -NoProfile -File $script:contract 2>&1)
        $LASTEXITCODE | Should -Be 0 -Because ($output -join "`n")
    }
}
