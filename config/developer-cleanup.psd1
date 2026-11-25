@{
    # Advisory logical-size budgets, not filesystem quotas. Tune for your workload.
    BudgetsGiB = @{
        'cargo-target' = 60
        'uv' = 20
        'cargo' = 10
        'npm' = 5
        'pnpm' = 5
        'bun' = 5
        'pip' = 3
        'go-build' = 5
        'go-mod' = 5
        'nuget' = 5
    }
    # Applied by an explicit Dagger cleanup run; does not reconfigure/restart the engine.
    Dagger = @{
        MaxUsedSpace = '40GB'
        TargetSpace = '30GB'
        ReservedSpace = '10GB'
        MinFreeSpace = '20GB'
    }
}
