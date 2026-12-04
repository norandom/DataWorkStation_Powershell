@{
    SchemaVersion = 1
    Package = @{
        Version = '1.11.9'
        Repository = 'quarto-dev/quarto-cli'
        Sha256 = 'eda220a2f39c392f622049de013ddf7b4dfdf019ba877f251be14ce43e5734d1'
        InstallRoot = '%LOCALAPPDATA%\Programs\Quarto'
        Command = 'bin\quarto.cmd'
    }
    TinyTeX = @{
        InstallRoot = '%APPDATA%\TinyTeX'
        UpdatePath = $false
    }
    QuantConfiguration = 'config\quant-research.psd1'
}
