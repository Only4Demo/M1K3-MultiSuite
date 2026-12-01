if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    $themeName = if ($env:M1K3_MS_OMP_THEME) { $env:M1K3_MS_OMP_THEME } else { "m1k3-default.omp.json" }
    $themePath = Join-Path $env:M1K3_MS_ROOT "assets\themes\$themeName"

    if (-not (Test-Path -LiteralPath $themePath)) {
        $themePath = Join-Path $env:M1K3_MS_ROOT "assets\themes\m1k3-default.omp.json"
    }

    oh-my-posh init pwsh --config $themePath | Invoke-Expression
}
