$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

$rulesPath = Join-Path $PSScriptRoot "firestore.rules"
$bookingPath = Join-Path $PSScriptRoot "docs\source-dumps\booking_rules.txt"

if (-not (Test-Path $rulesPath)) {
    throw "firestore.rules not found."
}

if (-not (Test-Path $bookingPath)) {
    throw "booking_rules.txt not found."
}

$rules = Get-Content $rulesPath -Raw
$booking = Get-Content $bookingPath -Raw

$rules = $rules.Replace("`r`n", "`n")
$booking = $booking.Replace("`r`n", "`n")

if ($rules.Contains("function validBookingCreation(")) {
    throw "Booking rules are already installed."
}

if (-not $booking.Contains("function validBookingCreation(")) {
    throw "booking_rules.txt is incomplete."
}

# ==========================================
# SAFE REPLACEMENT FUNCTION
# ==========================================

function Update-RuleText {
    param(
        [string]$Source,
        [string]$Pattern,
        [string]$Replacement,
        [string]$Label
    )

    $found = [regex]::Matches($Source, $Pattern)

    if ($found.Count -ne 1) {
        throw "$Label failed. Matches found: $($found.Count)"
    }

    Write-Host "[OK] $Label" -ForegroundColor Green

    return [regex]::Replace(
        $Source,
        $Pattern,
        $Replacement
    )
}

# ==========================================
# STEP 1: ISOLATE VALID ROOM FUNCTION
# ==========================================

$start = $rules.IndexOf("function validRoom(data)")

if ($start -lt 0) {
    throw "validRoom function not found."
}

$end = $rules.IndexOf("// USER ACCOUNTS", $start)

if ($end -lt 0) {
    throw "USER ACCOUNTS marker not found."
}

$validation = $rules.Substring(
    $start,
    $end - $start
)

# Only search inside validRoom.

$validation = Update-RuleText `
    -Source $validation `
    -Pattern "'lastAdminActionId'\s*\]\)" `
    -Replacement "'lastAdminActionId',`n        'lastBookingId'`n      ])" `
    -Label "Allow protected booking reference"

$rules = $rules.Substring(0, $start) `
    + $validation `
    + $rules.Substring($end)

# ==========================================
# STEP 2: ISOLATE ROOM COLLECTION
# ==========================================

$start = $rules.IndexOf("match /rooms/{roomId} {")

if ($start -lt 0) {
    throw "Room collection not found."
}

$end = $rules.IndexOf(
    "// ADMINISTRATIVE AUDIT LOGS",
    $start
)

if ($end -lt 0) {
    throw "Audit logs marker not found."
}

$roomRules = $rules.Substring(
    $start,
    $end - $start
)

# ==========================================
# STEP 3: PROTECT ROOM CREATION
# ==========================================

$roomRules = Update-RuleText `
    -Source $roomRules `
    -Pattern "(?s)(keys\(\)\.hasAny\(\[[^\]]*?)'lastAdminActionId'\s*\]\)" `
    -Replacement ('$1' + "'lastAdminActionId',`n          'lastBookingId'`n        ])") `
    -Label "Protect room creation"

# ==========================================
# STEP 4: PROTECT ROOM AVAILABILITY
# ==========================================

$roomRules = Update-RuleText `
    -Source $roomRules `
    -Pattern "(?s)(affectedKeys\(\)\.hasAny\(\[[^\]]*?)'lastAdminActionId'\s*\]\)" `
    -Replacement ('$1' + "'lastAdminActionId',`n            'lastBookingId',`n            'slotsAvailable',`n            'totalSlots'`n          ])") `
    -Label "Protect room capacity and availability"

# ==========================================
# STEP 5: ENABLE BOOKING TRANSACTIONS
# ==========================================

$roomRules = Update-RuleText `
    -Source $roomRules `
    -Pattern "\|\|\s*validPropertyModerationUpdate\(roomId\)\s*;" `
    -Replacement "|| validPropertyModerationUpdate(roomId)`n        || validBookingRoomUpdate(roomId);" `
    -Label "Enable booking transactions"

# ==========================================
# STEP 6: PROTECT PROPERTY HISTORY
# ==========================================

$roomRules = Update-RuleText `
    -Source $roomRules `
    -Pattern "(?s)allow delete:\s*if\s*isVerifiedOwner\(\).*?;" `
    -Replacement "allow delete: if false;" `
    -Label "Protect property history"

$rules = $rules.Substring(0, $start) `
    + $roomRules `
    + $rules.Substring($end)

# ==========================================
# STEP 7: INSERT BOOKING SECURITY
# ==========================================

$marker = "    // PROPERTY MANAGEMENT"

$found = [regex]::Matches(
    $rules,
    [regex]::Escape($marker)
)

if ($found.Count -ne 1) {
    throw "Property management marker is not unique."
}

$rules = $rules.Replace(
    $marker,
    $booking + "`n`n" + $marker
)

Write-Host "[OK] Booking security rules inserted" `
    -ForegroundColor Green

# ==========================================
# STEP 8: VALIDATE REQUIRED FUNCTIONS
# ==========================================

$required = @(
    "function validBookingCreation(",
    "function validBookingApproval(",
    "function validBookingCompletion(",
    "function validBookingRoomUpdate(",
    "function validPropertyModerationUpdate(",
    "function validRoleUpdate(",
    "function validOwnerVerificationUpdate(",
    "match /booking_requests/",
    "match /booking_locks/",
    "match /audit_logs/"
)

foreach ($item in $required) {
    if (-not $rules.Contains($item)) {
        throw "Missing required rule: $item"
    }
}

Write-Host "[OK] Required rules present" `
    -ForegroundColor Green

# ==========================================
# STEP 9: BACKUP AND SAVE
# ==========================================

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

$backup = "$rulesPath.$stamp.bak"

Copy-Item $rulesPath $backup

$encoding = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText(
    $rulesPath,
    $rules,
    $encoding
)

Write-Host ""
Write-Host "==========================================" `
    -ForegroundColor Cyan

Write-Host "Booking rules installed successfully." `
    -ForegroundColor Green

Write-Host "Existing administrative rules preserved." `
    -ForegroundColor Green

Write-Host "Backup: $backup" `
    -ForegroundColor Cyan

Write-Host "==========================================" `
    -ForegroundColor Cyan