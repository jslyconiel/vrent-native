$ErrorActionPreference = "Stop"

Set-Location (Split-Path $PSScriptRoot -Parent)

$requiredEnvironment = @{
    NODE_ENV = "development"
    PORT = "8787"
    FIREBASE_PROJECT_ID = "vrent-bh"
    USE_FIREBASE_EMULATORS = "true"
    FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9095"
    FIRESTORE_EMULATOR_HOST = "127.0.0.1:8085"
    MEDIA_UPLOAD_ENABLED = "true"
    MEDIA_CLEANUP_ENABLED = "true"
    MEDIA_DELETION_ENABLED = "true"
    MEDIA_VIDEO_ENABLED = "true"
    PAYMENTS_ENABLED = "true"
    OWNER_ANNOUNCEMENTS_ENABLED = "true"
    SYSTEM_ANNOUNCEMENTS_ENABLED = "true"
}

$previousEnvironment = @{}

try {

    foreach ($key in $requiredEnvironment.Keys) {

        $previousEnvironment[$key] = [Environment]::GetEnvironmentVariable(
            $key,
            "Process"
        )

        [Environment]::SetEnvironmentVariable(
            $key,
            $requiredEnvironment[$key],
            "Process"
        )

    }

    foreach ($port in @(9095, 8085)) {

        $available = Test-NetConnection -ComputerName 127.0.0.1 -Port $port -InformationLevel Quiet -WarningAction SilentlyContinue

        if (-not $available) {
            throw "Firebase emulator unavailable on port $port."
        }

    }

    Push-Location .\media-api

    try {

        Write-Host "Starting VRent development backend..." -ForegroundColor Cyan

        node .\src\server.cjs

        if ($LASTEXITCODE -ne 0) {
            throw "Development backend failed."
        }

    } finally {

        Pop-Location

    }

} finally {

    foreach ($key in $previousEnvironment.Keys) {

        [Environment]::SetEnvironmentVariable(
            $key,
            $previousEnvironment[$key],
            "Process"
        )

    }

}
