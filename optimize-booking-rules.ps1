$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

$rulesPath = Join-Path $PSScriptRoot "firestore.rules"

if (-not (Test-Path $rulesPath)) {
    throw "firestore.rules not found."
}

$rules = Get-Content $rulesPath -Raw

$rules = $rules.Replace("`r`n", "`n")

function Replace-RuleSection {
    param(
        [string]$Source,
        [string]$Pattern,
        [string]$Replacement,
        [string]$Label
    )

    $found = [regex]::Matches(
        $Source,
        $Pattern
    )

    if ($found.Count -ne 1) {
        throw "$Label failed. Matches: $($found.Count). No changes saved."
    }

    Write-Host "[OK] $Label" -ForegroundColor Green

    return [regex]::Replace(
        $Source,
        $Pattern,
        $Replacement
    )
}

# ==========================================
# 1. OPTIMIZE BOOKING STATUS DISPATCH
# ==========================================

$bookingPattern = '(?s)allow update:\s*if\s+validBookingCancellation\(bookingId\)\s*\|\|\s*validBookingApproval\(bookingId\)\s*\|\|\s*validBookingRejection\(bookingId\)\s*\|\|\s*validBookingActivation\(bookingId\)\s*\|\|\s*validBookingCompletion\(bookingId\);'

$bookingReplacement = @'
allow update: if signedIn()
        && (
          (
            resource.data.status == 'pending'
            && (
              (
                request.resource.data.status == 'cancelled'
                && validBookingCancellation(bookingId)
              )
              ||
              (
                request.resource.data.status == 'approved'
                && validBookingApproval(bookingId)
              )
              ||
              (
                request.resource.data.status == 'rejected'
                && validBookingRejection(bookingId)
              )
            )
          )
          ||
          (
            resource.data.status == 'approved'
            && request.resource.data.status == 'active'
            && validBookingActivation(bookingId)
          )
          ||
          (
            resource.data.status == 'active'
            && request.resource.data.status == 'completed'
            && validBookingCompletion(bookingId)
          )
        );
'@

$rules = Replace-RuleSection `
    -Source $rules `
    -Pattern $bookingPattern `
    -Replacement $bookingReplacement `
    -Label "Optimized booking status dispatch"

# ==========================================
# 2. REMOVE REDUNDANT OWNER ROLE CHECK
# ==========================================

$approvalPattern = '(?s)return isVerifiedOwner\(\)\s*&& ownsBooking\(before\)'

$approvalReplacement = @'
return isVerifiedOwner()
        && before.ownerId == request.auth.uid
'@

$rules = Replace-RuleSection `
    -Source $rules `
    -Pattern $approvalPattern `
    -Replacement $approvalReplacement `
    -Label "Optimized owner approval authentication"

# ==========================================
# 3. OPTIMIZE BOOKING PARTICIPANT CHECKS
# ==========================================

$ownerPattern = '(?s)return isOwner\(\)\s*&& data.ownerId == request.auth.uid;'

$ownerReplacement = @'
return signedIn()
        && data.ownerId == request.auth.uid
        && isOwner();
'@

$rules = Replace-RuleSection `
    -Source $rules `
    -Pattern $ownerPattern `
    -Replacement $ownerReplacement `
    -Label "Optimized booking owner check"

$renterPattern = '(?s)return isRenter\(\)\s*&& data.renterId == request.auth.uid;'

$renterReplacement = @'
return signedIn()
        && data.renterId == request.auth.uid
        && isRenter();
'@

$rules = Replace-RuleSection `
    -Source $rules `
    -Pattern $renterPattern `
    -Replacement $renterReplacement `
    -Label "Optimized booking renter check"

# ==========================================
# 4. CHECK PROTECTED FIELDS BEFORE VALIDATION
# ==========================================

$roomPattern = '(?s)&& validRoom\(request.resource.data\)\s*(&& !request.resource.data.diff\(resource.data\)\s*\.affectedKeys\(\).hasAny\(\[[^\]]*\]\))'

$roomReplacement = '$1' + "`n`n        && validRoom(request.resource.data)"

$rules = Replace-RuleSection `
    -Source $rules `
    -Pattern $roomPattern `
    -Replacement $roomReplacement `
    -Label "Optimized property validation order"

# ==========================================
# 5. ROUTE PROTECTED PROPERTY UPDATES
# ==========================================

$roomDispatchPattern = '(?s)\|\| validPropertyModerationUpdate\(roomId\)\s*\|\| validBookingRoomUpdate\(roomId\);'

$roomDispatchReplacement = @'
|| (
        request.resource.data.diff(resource.data)
          .affectedKeys().hasAny([
            'isRestricted'
          ])
        && validPropertyModerationUpdate(roomId)
      )
      || (
        request.resource.data.diff(resource.data)
          .affectedKeys().hasAny([
            'slotsAvailable'
          ])
        && validBookingRoomUpdate(roomId)
      );
'@

$rules = Replace-RuleSection `
    -Source $rules `
    -Pattern $roomDispatchPattern `
    -Replacement $roomDispatchReplacement `
    -Label "Optimized protected property update dispatch"

# ==========================================
# 6. VERIFY SECURITY FUNCTIONS
# ==========================================

$required = @(
    "function validBookingCreation(",
    "function validBookingCancellation(",
    "function validBookingApproval(",
    "function validBookingRejection(",
    "function validBookingActivation(",
    "function validBookingCompletion(",
    "function validBookingRoomUpdate(",
    "function validBookingLockCreation(",
    "function validBookingLockDeletion(",
    "function validSuspensionUpdate(",
    "function validOwnerVerificationUpdate(",
    "function validRoleUpdate(",
    "function validPropertyModerationUpdate(",
    "match /audit_logs/",
    "match /booking_requests/",
    "match /booking_locks/"
)

foreach ($item in $required) {

    if (-not $rules.Contains($item)) {

        throw "Missing security component: $item"

    }

}

Write-Host "[OK] Required security functions preserved" -ForegroundColor Green

# ==========================================
# 7. BACKUP AND SAVE
# ==========================================

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

$backup = "$rulesPath.$stamp.optimization.bak"

Copy-Item $rulesPath $backup

$encoding = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText(
    $rulesPath,
    $rules,
    $encoding
)

Write-Host ""

Write-Host "==========================================" -ForegroundColor Cyan

Write-Host "Firestore rules optimized successfully." -ForegroundColor Green

Write-Host "Existing security validators preserved." -ForegroundColor Green

Write-Host "Backup: $backup" -ForegroundColor Cyan

Write-Host "==========================================" -ForegroundColor Cyan