
$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

# Configure Java
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"

$javaExe = Join-Path $env:JAVA_HOME "bin\java.exe"

if (-not (Test-Path $javaExe)) {
    Write-Host "Java installation not found." -ForegroundColor Red
    exit 1
}

$env:Path = "$env:JAVA_HOME\bin;$env:Path"

Write-Host "Java configured successfully." -ForegroundColor Green

java -version

# Check required Firebase files
$requiredFiles = @(
    "firebase.json",
    "firestore.rules",
    "firestore.indexes.json"
)

foreach ($file in $requiredFiles) {
    if (-not (Test-Path $file)) {
        Write-Host "Missing file: $file" -ForegroundColor Red
        exit 1
    }
}

Write-Host "Starting VRent Firebase Emulators..." -ForegroundColor Cyan

$firebaseArgs = @(
    "emulators:start",
    "--only", "auth,firestore",
    "--project", "vrent-bh",
    "--config", "firebase.json",
    "--export-on-exit=./emulator-data"
)

# Import existing test data only if available
if (Test-Path ".\emulator-data\firebase-export-metadata.json") {
    Write-Host "Loading saved emulator data..." -ForegroundColor Green
    $firebaseArgs += "--import=./emulator-data"
} else {
    Write-Host "Starting with a fresh local database." -ForegroundColor Yellow
}

firebase @firebaseArgs
