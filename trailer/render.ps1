param([switch]$MainOnly)
$ErrorActionPreference = 'Stop'
$pythonCommand = Get-Command python -ErrorAction SilentlyContinue
if ($pythonCommand) {
    $trailerPython = $pythonCommand.Source
} else {
    $trailerPython = Join-Path $env:USERPROFILE '.cache/codex-runtimes/codex-primary-runtime/dependencies/python/python.exe'
}
if (-not (Test-Path -LiteralPath $trailerPython)) {
    throw 'Install Python 3.11+ and run: python -m pip install -r trailer/requirements.txt'
}
if ($MainOnly) {
    & $trailerPython "$PSScriptRoot/src/build.py" --main-only
} else {
    & $trailerPython "$PSScriptRoot/src/build.py"
}
if ($LASTEXITCODE -ne 0) { throw 'Trailer rendering or validation failed.' }
