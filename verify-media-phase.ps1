
$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$ApiRoot = Join-Path $Root "media-api"

$script:Passed = 0
$script:Failed = 0

function Invoke-Verification {
    param(
        [string]$Name,
        [string]$Directory,
        [scriptblock]$Command
    )

    Write-Host ""
    Write-Host "===================================="
    Write-Host $Name -ForegroundColor Cyan
    Write-Host "===================================="

    Push-Location $Directory

    try {
        $global:LASTEXITCODE = 0

        & $Command

        if ($LASTEXITCODE -eq 0) {
            $script:Passed++

            Write-Host "[PASS] $Name" `
                -ForegroundColor Green
        }
        else {
            $script:Failed++

            Write-Host "[FAIL] $Name" `
                -ForegroundColor Red
        }
    }
    catch {
        $script:Failed++

        Write-Host "[FAIL] $Name" `
            -ForegroundColor Red

        Write-Host $_.Exception.Message
    }
    finally {
        Pop-Location
    }
}

Write-Host ""
Write-Host "VRENT PHASE 6 FINAL VERIFICATION" `
    -ForegroundColor Green

Invoke-Verification `
    -Name "Flutter dependencies" `
    -Directory $Root `
    -Command {
        flutter pub get
    }

Invoke-Verification `
    -Name "Flutter static analysis" `
    -Directory $Root `
    -Command {
        flutter analyze
    }

Invoke-Verification `
    -Name "Flutter automated tests" `
    -Directory $Root `
    -Command {
        flutter test --reporter expanded
    }

Invoke-Verification `
    -Name "Backend automated tests" `
    -Directory $ApiRoot `
    -Command {
        npm test
    }

Invoke-Verification `
    -Name "Backend dependency audit" `
    -Directory $ApiRoot `
    -Command {
        npm audit --omit=dev
    }

Invoke-Verification `
    -Name "FFmpeg availability" `
    -Directory $ApiRoot `
    -Command {
        ffmpeg -version
    }

Invoke-Verification `
    -Name "FFprobe availability" `
    -Directory $ApiRoot `
    -Command {
        ffprobe -version
    }

Invoke-Verification `
    -Name "Backend JavaScript syntax" `
    -Directory $ApiRoot `
    -Command {
        $files = Get-ChildItem `
            .\src `
            -Recurse `
            -File `
            -Filter "*.cjs"

        if (-not $files) {
            throw "No backend source files found."
        }

        foreach ($file in $files) {
            node --check $file.FullName

            if ($LASTEXITCODE -ne 0) {
                throw "Invalid syntax: $($file.Name)"
            }
        }
    }

Write-Host ""
Write-Host "===================================="
Write-Host "VERIFICATION SUMMARY"
Write-Host "===================================="

Write-Host "Passed: $script:Passed" `
    -ForegroundColor Green

Write-Host "Failed: $script:Failed" `
    -ForegroundColor Red

Write-Host ""

if ($script:Failed -gt 0) {
    Write-Host "VERIFICATION FAILED" `
        -ForegroundColor Red

    Write-Host "Resolve failed checks before activation."

    exit 1
}

Write-Host "ALL AUTOMATED CHECKS PASSED" `
    -ForegroundColor Green

Write-Host ""
Write-Host "Manual integration testing is still required."
Write-Host "Cloud media feature flags remain disabled."

exit 0
