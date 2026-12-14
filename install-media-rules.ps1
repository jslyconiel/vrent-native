$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

$rulesPath = Join-Path $PSScriptRoot "firestore.rules"

$mediaPath = Join-Path $PSScriptRoot "docs\source-dumps\media_rules.txt"

Write-Host ""
Write-Host "====================================="
Write-Host "VRent Phase 6 Media Rules Installer"
Write-Host "====================================="
Write-Host ""

if (!(Test-Path $rulesPath)) {
    throw "firestore.rules was not found."
}

if (!(Test-Path $mediaPath)) {
    throw "media_rules.txt was not found."
}

$rules = [System.IO.File]::ReadAllText($rulesPath)

$media = [System.IO.File]::ReadAllText($mediaPath)

if ($rules.Contains("PHASE 6 - PROPERTY MEDIA SECURITY")) {

    Write-Host "[SKIP] Media rules are already installed." `
        -ForegroundColor Yellow

    exit 0
}

$requiredExisting = @(
    "match /rooms/",
    "match /users/",
    "match /booking_requests/",
    "match /booking_locks/"
)

foreach ($item in $requiredExisting) {

    if (!$rules.Contains($item)) {

        throw "Required existing rule not found: $item"
    }
}

$pattern = '(?m)^[ \t]*match\s+/\{document=\*\*\}\s*\{'

$matches = [regex]::Matches(
    $rules,
    $pattern
)

if ($matches.Count -ne 1) {

    throw "Expected exactly one default-deny match. No changes made."
}

$position = $matches[0].Index

$updated = $rules.Insert(
    $position,
    "`r`n" + $media.TrimEnd() + "`r`n`r`n"
)

$requiredMedia = @(
    "function mediaAccountActive()",
    "function mediaAdministrator()",
    "function mediaPropertyOwner(propertyId)",
    "match /rooms/{propertyId}/media/{mediaId}",
    "match /media_upload_sessions/{sessionId}",
    "match /media_quotas/{propertyId}",
    "match /media_cleanup_queue/{taskId}"
)

foreach ($item in $requiredMedia) {

    if (!$updated.Contains($item)) {

        throw "Media validation failed: $item"
    }
}

foreach ($item in $requiredExisting) {

    if (!$updated.Contains($item)) {

        throw "Existing rule preservation failed: $item"
    }
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

$backup = "$rulesPath.$stamp.media.bak"

Copy-Item $rulesPath $backup

$utf8 = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText(
    $rulesPath,
    $updated,
    $utf8
)

Write-Host "[OK] Existing rules preserved." `
    -ForegroundColor Green

Write-Host "[OK] Property media rules installed." `
    -ForegroundColor Green

Write-Host "[OK] Upload session rules installed." `
    -ForegroundColor Green

Write-Host "[OK] Media quota rules installed." `
    -ForegroundColor Green

Write-Host "[OK] Cleanup queue rules installed." `
    -ForegroundColor Green

Write-Host ""
Write-Host "Backup: $backup"

Write-Host ""
Write-Host "Installation successful." `
    -ForegroundColor Green

Write-Host "Do not deploy until emulator tests pass."