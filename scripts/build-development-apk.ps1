$ErrorActionPreference = "Stop"

Set-Location (Split-Path $PSScriptRoot -Parent)

flutter build apk --debug --dart-define-from-file=config/development.android.json

if ($LASTEXITCODE -ne 0) {
    throw "Development APK build failed."
}

$apk = ".\build\app\outputs\flutter-apk\app-debug.apk"

if (-not (Test-Path $apk)) {
    throw "APK not found."
}

Get-Item $apk | Select-Object FullName, Length, LastWriteTime

Get-FileHash $apk -Algorithm SHA256

Write-Host "Development APK ready." -ForegroundColor Green
