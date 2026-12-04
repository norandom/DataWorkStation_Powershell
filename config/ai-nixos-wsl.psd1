@{
    SchemaVersion = 1
    ReleaseTag = '2605.7.2'
    AssetSha256 = 'e7180ad555fdcb8e1e057e2ef056de467603a5e502ff8531053738371be3f6b9'
    AssetSizeBytes = 577813513
    DistributionVariable = 'WSL_AI_DISTRIBUTION'
    DailyUserVariable = 'WSL_AI_USER'
    PlanDistribution = 'NixOS-AI'
    PlanDailyUser = 'ai'
    MaintenanceUser = 'ai-maint'
    InstallLocation = '%LOCALAPPDATA%\WSL\NixOS-AI'
    FlakeTarget = 'ai-workstation'
    RequiredCommands = @('opencode', 'nono', 'ai-workstation-self-check')
    SourceFiles = @('flake.nix', 'flake.lock', 'configuration.nix', 'self-check.nix', 'opencode-profile.json')
    OpenCode = @{
        Version = '2.4.4'
        Uri = 'https://registry.npmjs.org/@opencode/cli-linux-x64/-/cli-linux-x64-2.4.4.tgz'
        Sha256 = '199f7fedf5d86784d2143a1d2315a38dd1f1f98431acac2caf96e01391fed251'
        InstallPath = '/run/current-system/sw/bin/opencode'
    }
    Nono = @{
        InstallCommand = 'brew install nono'
        OwnerUser = 'ai-maint'
        MinimumVersion = '0.55.0'
        ExpectedVersion = '0.73.0'
        Profile = '/etc/nono/opencode-profile.json'
        ProfileSha256 = '0112cf5b52dfbf954f1dd84856852043919d9466ca108afe5bfb0735f5402495'
        UpstreamProfile = 'nolabs-ai/opencode'
        BrewPrefix = '/home/linuxbrew/.linuxbrew'
    }
}
