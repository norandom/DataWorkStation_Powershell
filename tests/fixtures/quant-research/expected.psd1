@{
    SchemaVersion = 1
    Python = '3.12'
    BaseName = 'quant-base'
    OverlayName = 'study'
    OverlayBaseSource = '../../quant-base'
    BaseDependencies = @('openbb', 'numpy', 'pandas')
    NotebookPackages = @('jupyterlab', 'ipykernel')
    ProtectedFiles = @('notebooks/analysis.ipynb', 'dataset.csv', '.env.local')
}
