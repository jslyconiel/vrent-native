
$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$ApiRoot = Join-Path $Root "media-api"

$script:Passed = 0
$script:Failed = 0
$script:Warnings = 0

function Write-Pass {
    param([string]$Message)

    $script:Passed++

    Write-Host "[PASS] $Message" `
        -ForegroundColor Green
}

function Write-Fail {
    param([string]$Message)

    $script:Failed++

    Write-Host "[FAIL] $Message" `
        -ForegroundColor Red
}

function Write-WarningResult {
    param([string]$Message)

    $script:Warnings++

    Write-Host "[WARN] $Message" `
        -ForegroundColor Yellow
}

function Write-Section {
    param([string]$Title)

    Write-Host ""
    Write-Host "========================================" `
        -ForegroundColor DarkYellow

    Write-Host $Title `
        -ForegroundColor Cyan

    Write-Host "========================================" `
        -ForegroundColor DarkYellow
}

function Test-RequiredFile {
    param([string]$RelativePath)

    $Path = Join-Path $ApiRoot $RelativePath

    if (Test-Path $Path -PathType Leaf) {
        Write-Pass "$RelativePath exists"
    }
    else {
        Write-Fail "$RelativePath is missing"
    }
}

Write-Host ""
Write-Host "VRENT MEDIA SECURITY AUDIT" `
    -ForegroundColor Green

Write-Host "Read-only diagnostic inspection"
Write-Host "Project: $Root"

if (-not (Test-Path $ApiRoot)) {
    Write-Fail "media-api directory not found"
    exit 1
}

# ========================================
# 1. REQUIRED BACKEND FILES
# ========================================

Write-Section "1. Backend file structure"

$RequiredFiles = @(
    "package.json",
    "src\server.cjs",
    "src\routes\media.cjs",
    "src\config\upload-policy.cjs",
    "src\config\video-policy.cjs",
    "src\config\deletion-policy.cjs",
    "src\services\storage-service.cjs",
    "src\services\file-verification-service.cjs",
    "src\services\finalized-storage-service.cjs",
    "src\services\upload-completion-service.cjs",
    "src\services\media-management-service.cjs",
    "src\services\media-deletion-service.cjs",
    "src\services\media-deletion-queue-service.cjs",
    "src\services\ffmpeg-service.cjs",
    "src\services\video-verification-service.cjs"
)

foreach ($File in $RequiredFiles) {
    Test-RequiredFile $File
}

# ========================================
# 2. ENVIRONMENT CONFIGURATION
# ========================================

Write-Section "2. Environment configuration"

$EnvPath = Join-Path $ApiRoot ".env"
$Environment = @{}

if (Test-Path $EnvPath) {
    Write-Pass ".env exists"

    foreach ($Line in Get-Content $EnvPath) {
        $Trimmed = $Line.Trim()

        if (
            $Trimmed -eq "" -or
            $Trimmed.StartsWith("#")
        ) {
            continue
        }

        if ($Trimmed -match "^([^=]+)=(.*)$") {
            $Key = $Matches[1].Trim()
            $Value = $Matches[2].Trim()

            $Environment[$Key] = $Value
        }
    }
}
else {
    Write-Fail ".env is missing"
}

$RequiredVariables = @(
    "PORT",
    "NODE_ENV",
    "FIREBASE_PROJECT_ID",
    "B2_KEY_ID",
    "B2_APPLICATION_KEY",
    "B2_BUCKET_NAME",
    "B2_ENDPOINT",
    "B2_REGION"
)

foreach ($Variable in $RequiredVariables) {
    if (
        $Environment.ContainsKey($Variable) -and
        -not [string]::IsNullOrWhiteSpace(
            $Environment[$Variable]
        )
    ) {
        Write-Pass "$Variable is configured"
    }
    else {
        Write-Fail "$Variable is missing or empty"
    }
}

# Never print credential values.

# ========================================
# 3. FEATURE FLAGS
# ========================================

Write-Section "3. Media feature flags"

$FeatureFlags = @(
    "MEDIA_UPLOAD_ENABLED",
    "MEDIA_VIDEO_ENABLED",
    "MEDIA_DELETION_ENABLED",
    "MEDIA_CLEANUP_ENABLED"
)

foreach ($Flag in $FeatureFlags) {
    if (-not $Environment.ContainsKey($Flag)) {
        Write-WarningResult "$Flag is not explicitly configured"
        continue
    }

    $Value = $Environment[$Flag].
        Trim().
        ToLowerInvariant()

    if ($Value -eq "false") {
        Write-Pass "$Flag is disabled in .env"
    }
    else {
        Write-Fail "$Flag must remain false during integration"
    }
}

Write-WarningResult `
    "Environment flags alone do not verify runtime policy"

# ========================================
# 4. DEVELOPMENT ENVIRONMENT
# ========================================

Write-Section "4. Firebase development isolation"

if ($Environment["NODE_ENV"] -eq "development") {
    Write-Pass "NODE_ENV is development"
}
else {
    Write-Fail "NODE_ENV is not development"
}

if (
    $Environment["USE_FIREBASE_EMULATORS"] `
        -eq "true"
) {
    Write-Pass "Firebase emulators requested"
}
else {
    Write-Fail "Firebase emulator mode is not enabled"
}

if (
    $Environment["FIREBASE_AUTH_EMULATOR_HOST"] `
        -eq "127.0.0.1:9095"
) {
    Write-Pass "Auth emulator endpoint matches VRent"
}
else {
    Write-WarningResult "Check Auth emulator endpoint"
}

if (
    $Environment["FIRESTORE_EMULATOR_HOST"] `
        -eq "127.0.0.1:8085"
) {
    Write-Pass "Firestore emulator endpoint matches VRent"
}
else {
    Write-WarningResult "Check Firestore emulator endpoint"
}

$BucketName = $Environment["B2_BUCKET_NAME"]

if ($BucketName -match "dev|test|sandbox") {
    Write-Pass "Bucket name indicates development storage"
}
else {
    Write-WarningResult `
        "Development bucket isolation is not confirmed"
}

# ========================================
# 5. JAVASCRIPT SYNTAX
# ========================================

Write-Section "5. Backend JavaScript syntax"

if (Get-Command node -ErrorAction SilentlyContinue) {
    $SourcePath = Join-Path $ApiRoot "src"

    if (Test-Path $SourcePath) {
        $SourceFiles = Get-ChildItem `
            $SourcePath `
            -Recurse `
            -File `
            -Filter "*.cjs"

        foreach ($File in $SourceFiles) {
            & node --check $File.FullName

            if ($LASTEXITCODE -eq 0) {
                Write-Pass "$($File.Name) syntax valid"
            }
            else {
                Write-Fail "$($File.Name) syntax invalid"
            }
        }
    }
    else {
        Write-Fail "Backend src directory missing"
    }
}
else {
    Write-Fail "Node.js not found"
}

# ========================================
# 6. VIDEO DEPENDENCIES
# ========================================

Write-Section "6. Video processing dependencies"

if (Get-Command ffmpeg -ErrorAction SilentlyContinue) {
    Write-Pass "FFmpeg is available on PATH"
}
else {
    Write-WarningResult "FFmpeg not found on PATH"
}

if (Get-Command ffprobe -ErrorAction SilentlyContinue) {
    Write-Pass "FFprobe is available on PATH"
}
else {
    Write-WarningResult "FFprobe not found on PATH"
}

# ========================================
# 7. FIRESTORE CONFIGURATION
# ========================================

Write-Section "7. Firestore configuration"

$FirebaseFiles = @(
    "firebase.json",
    "firestore.rules",
    "firestore.indexes.json"
)

foreach ($File in $FirebaseFiles) {
    $Path = Join-Path $Root $File

    if (Test-Path $Path) {
        Write-Pass "$File exists"
    }
    else {
        Write-Fail "$File is missing"
    }
}

# ========================================
# 8. GIT SECRET PROTECTION
# ========================================

Write-Section "8. Git credential protection"

if (Get-Command git -ErrorAction SilentlyContinue) {
    Push-Location $Root

    try {
        & git rev-parse --is-inside-work-tree `
            2>$null | Out-Null

        if ($LASTEXITCODE -eq 0) {
            & git ls-files --error-unmatch `
                "media-api/.env" `
                2>$null | Out-Null

            if ($LASTEXITCODE -eq 0) {
                Write-Fail "media-api/.env is tracked by Git"
            }
            else {
                Write-Pass "media-api/.env is not tracked"

                & git check-ignore -q "media-api/.env"

                if ($LASTEXITCODE -eq 0) {
                    Write-Pass "media-api/.env is ignored"
                }
                else {
                    Write-Fail "media-api/.env is not ignored"
                }
            }
        }
        else {
            Write-WarningResult "Project is not a Git repository"
        }
    }
    finally {
        Pop-Location
    }
}
else {
    Write-WarningResult "Git is unavailable"
}

# ========================================
# AUDIT SUMMARY
# ========================================

Write-Section "AUDIT SUMMARY"

Write-Host "Passed:   $script:Passed" `
    -ForegroundColor Green

Write-Host "Warnings: $script:Warnings" `
    -ForegroundColor Yellow

Write-Host "Failed:   $script:Failed" `
    -ForegroundColor Red

Write-Host ""

if ($script:Failed -gt 0) {
    Write-Host "AUDIT FAILED" `
        -ForegroundColor Red

    Write-Host "Resolve failed checks before enabling media."

    exit 1
}

if ($script:Warnings -gt 0) {
    Write-Host "AUDIT COMPLETED WITH WARNINGS" `
        -ForegroundColor Yellow
}
else {
    Write-Host "ALL PRELIMINARY CHECKS PASSED" `
        -ForegroundColor Green
}

Write-Host ""
Write-Host "This audit does not certify production security."
Write-Host "Keep all media feature flags disabled."

exit 0
