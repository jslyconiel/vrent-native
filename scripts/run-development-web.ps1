$ErrorActionPreference = "Stop"

Set-Location (Split-Path $PSScriptRoot -Parent)

flutter run -d chrome --dart-define-from-file=config/development.web.json

if ($LASTEXITCODE -ne 0) {
    throw "Development web launch failed."
}
