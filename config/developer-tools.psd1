@{
    CodeQL = @{
        Version = '2.27.6'
        Sha256 = 'cad31b330723e63036c9f999a8621d3d759fe9af25f58e9d70f4d163afe88289'
    }
    TTD = @{
        Version = '1.11.611.0'
        Url = 'https://windbg.download.prss.microsoft.com/dbazure/prod/1-11-611-0/TTD.msixbundle'
    }
    Dagger = @{
        Version = '0.21.12'
        Sha256 = '990ef9cd7050ae1a911f5dc7d4a2a6e511dd665f63935b4d0c2678ba539513c8'
        EngineImage = 'registry.dagger.io/engine:v0.21.12'
    }
    DockerDesktop = @{
        # Per-user install; its WSL distro and data disk live beside the other distros on D:.
        Distribution = 'docker-desktop'
        WslDistroDir = 'D:\Docker'
        Context = 'desktop-linux'
        RetiredWslDistributions = @('podman-machine-default')
    }
    TrailOfBitsPacks = @(
        'trailofbits/cpp-all'
        'trailofbits/cpp-queries'
        'trailofbits/go-queries'
        'trailofbits/java-queries'
    )
}
