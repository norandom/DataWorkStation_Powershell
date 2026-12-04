@{
    Package = 'spec-kit-ears-tdd'
    # Since 1.0.0 ears-sdd is a standalone Rust binary; validation needs neither Python nor Spec Kit.
    Version = '1.0.0'
    ReleaseTag = 'v1.0.0'
    Url = 'https://github.com/norandom/spec-kit-ears-tdd/releases/download/v1.0.0/ears-sdd-x86_64-pc-windows-msvc.zip'
    Sha256 = 'f79488aa7a57b93ca92c4c68aa1d650d858edf8c50613674bde2f74f64ac3ef5'
    Executable = 'ears-sdd.exe'
    # SHA-256 of ears-sdd.exe inside the pinned archive; the installed and command copies must match it.
    ExecutableSha256 = '2d88ab583b31264ee0aca9e86543bb0417985a98dd17de955611b1fd0a67e083'
    InstallRoot = '%LOCALAPPDATA%\Programs\ears-sdd'
    CommandDirectory = '%USERPROFILE%\.local\bin'
    # Pre-1.0 releases were a Python wheel installed as this uv tool; Ensure retires it.
    LegacyUvTool = 'spec-kit-ears-tdd'
    # `ears-sdd init` registers the policy through the upstream `specify` CLI, now a separate uv tool.
    SpecifyCliPackage = 'specify-cli'
    SpecifyCliVersion = '0.16.3'
    SpecifyCliUrl = 'https://files.pythonhosted.org/packages/35/c3/6e4c4fe1054f539fbce14e605e32513bfcd85d9adcd7b7bd25b1aae74e2d/specify_cli-0.16.3-py3-none-any.whl'
    SpecifyCliSha256 = '4fede761810a727c4f00d239abfe9cda4c44559b7cb17e4262ebc0b4aaa85dd8'
    Repository = 'https://github.com/norandom/spec-kit-ears-tdd'
}
