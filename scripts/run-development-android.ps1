$ErrorActionPreference = "Stop"

Set-Location (Split-Path $PSScriptRoot -Parent)

flutter run --dart-define-from-file=config/development.android.json

if ($LASTEXITCODE -ne 0) {
    throw "Development Android launch failed."
}
