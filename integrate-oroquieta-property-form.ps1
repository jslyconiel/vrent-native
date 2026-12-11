
$ErrorActionPreference = "Stop"

Set-Location "D:\vrent_native"

$path = ".\lib\features\owner\property_form_screen.dart"

if (!(Test-Path $path)) {
    throw "Property form file not found."
}

$requiredFiles = @(
    ".\lib\features\maps\config\service_area_config.dart",
    ".\lib\features\maps\data\oroquieta_barangays.dart",
    ".\lib\features\maps\services\property_location_policy.dart",
    ".\lib\features\maps\widgets\oroquieta_barangay_field.dart",
    ".\lib\features\maps\widgets\service_area_panel.dart",
    ".\lib\features\maps\widgets\location_verification_status.dart",
    ".\lib\features\maps\widgets\property_location_field.dart"
)

foreach ($file in $requiredFiles) {
    if (!(Test-Path $file)) {
        throw "Required file missing: $file"
    }
}

$source = Get-Content $path -Raw

if ($source.Contains("final _locationPolicy")) {
    throw "Oroquieta integration already exists."
}

$backup = "$path.backup-$(Get-Date -Format 'yyyyMMdd-HHmmss')"

Copy-Item $path $backup

function Replace-Required {
    param(
        [string]$Content,
        [string]$Pattern,
        [string]$Replacement
    )

    $matches = [regex]::Matches($Content, $Pattern)

    if ($matches.Count -ne 1) {
        throw "Expected exactly one match: $Pattern"
    }

    return [regex]::Replace(
        $Content,
        $Pattern,
        [System.Text.RegularExpressions.MatchEvaluator]{
            param($match)
            return $Replacement
        }
    )
}

# ==========================================
# 1. ADD IMPORTS
# ==========================================

$imports = @'
import 'package:vrent/features/maps/config/service_area_config.dart';
import 'package:vrent/features/maps/data/oroquieta_barangays.dart';
import 'package:vrent/features/maps/services/property_location_policy.dart';
import 'package:vrent/features/maps/widgets/oroquieta_barangay_field.dart';
import 'package:vrent/features/maps/widgets/service_area_panel.dart';
import 'package:vrent/features/maps/widgets/location_verification_status.dart';

'@

$source = $imports + "`r`n" + $source

# ==========================================
# 2. ADD LOCATION POLICY
# ==========================================

$source = Replace-Required `
    $source `
    'final _repository = OwnerRepository\(\);' `
    @'
final _repository = OwnerRepository();

  final _locationPolicy = const PropertyLocationPolicy();

  String? _barangayError;
'@

# ==========================================
# 3. INITIALIZE CITY
# ==========================================

$source = Replace-Required `
    $source `
    "_city = TextEditingController\(text: room\?\.city \?\? 'Oroquieta'\);" `
    @'
_city = TextEditingController(
      text: room?.city ?? ServiceAreaConfig.city,
    );
'@

# ==========================================
# 4. NORMALIZE EXISTING BARANGAY
# ==========================================

$source = Replace-Required `
    $source `
    "_barangay = TextEditingController\(text: room\?\.barangay \?\? ''\);" `
    @'
_barangay = TextEditingController(
      text: OroquietaBarangays.canonicalName(
        room?.barangay ?? '',
      ) ?? '',
    );
'@

# ==========================================
# 5. VALIDATE LOCATION STAGE
# ==========================================

$source = Replace-Required `
    $source `
    'if \(!valid\) return false;' `
    @'
if (!valid) return false;

    if (step == 1) {
      final barangayError =
          OroquietaBarangays.isValid(_barangay.text)
              ? null
              : 'Select a valid Oroquieta City barangay.';

      setState(() {
        _barangayError = barangayError;
      });

      final addressError = _locationPolicy.validateAddress(
        city: _city.text,
        barangay: _barangay.text,
        street: _location.text,
      );

      if (addressError != null) {
        _message(addressError);
        return false;
      }
    }
'@

# ==========================================
# 6. NORMALIZE SAVED ADDRESS
# ==========================================

$source = Replace-Required `
    $source `
    'city: _city\.text\.trim\(\),' `
    'city: _locationPolicy.normalizeCity(_city.text),'

$source = Replace-Required `
    $source `
    'barangay: _barangay\.text\.trim\(\),' `
    'barangay: _locationPolicy.normalizeBarangay(_barangay.text),'

# ==========================================
# 7. CHECK EXISTING PUBLISHED PROPERTIES
# ==========================================

$source = Replace-Required `
    $source `
    'final total = int\.parse\(_totalSlots\.text\.trim\(\)\);' `
    @'
if (widget.room?.isPublished == true) {
      final publicationError =
          _locationPolicy.validatePublication(
        city: _city.text,
        barangay: _barangay.text,
        street: _location.text,
        point: _propertyLocation,
      );

      if (publicationError != null) {
        _message(publicationError);

        setState(() => _step = 1);

        _scrollToTop();

        return;
      }
    }

    final total = int.parse(_totalSlots.text.trim());
'@

# ==========================================
# 8. REPLACE LOCATION STAGE UI
# ==========================================

$locationStage = @'
List<Widget> _locationInformation() {
    final unsupportedExistingCity =
        !ServiceAreaConfig.isSupportedCity(_city.text);

    return [
      const ServiceAreaPanel(),

      const SizedBox(height: 22),

      if (unsupportedExistingCity) ...[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.elevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: const Color(0xFFE57373),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unsupported existing city',
                style: TextStyle(
                  color: Color(0xFFE57373),
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Current city: ${_city.text}',
                style: const TextStyle(
                  color: AppColors.sage,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Only correct this address if the property '
                'is physically located within Oroquieta City.',
                style: TextStyle(
                  color: AppColors.sage,
                  height: 1.5,
                ),
              ),

              const SizedBox(height: 12),

              PremiumButton(
                label: 'Correct property city',
                outlined: true,
                onPressed: _saving || !_canManage
                    ? null
                    : () {
                        setState(() {
                          _city.text = ServiceAreaConfig.city;
                          _barangay.clear();
                          _location.clear();
                          _propertyLocationChanged = true;
                          _selectedPropertyLocation = null;
                        });
                      },
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),
      ],

      OroquietaBarangayField(
        value: _barangay.text,
        enabled: !_saving &&
            _canManage &&
            !unsupportedExistingCity,
        errorText: _barangayError,
        onChanged: (value) {
          if (_saving || !_canManage) return;

          setState(() {
            _barangay.text = value;
            _barangayError = null;
          });
        },
      ),

      const SizedBox(height: 20),

      _field(
        _location,
        'Complete property address',
        hint: 'Street, house number, or purok',
        icon: Icons.home_outlined,
        lines: 2,
        maxLength: 250,
        validator: (value) => _required(
          value,
          maximum: 250,
        ),
      ),

      _field(
        _school,
        'Nearby school in Oroquieta City',
        icon: Icons.school_outlined,
      ),

      _field(
        _landmark,
        'Nearby landmark in Oroquieta City',
        icon: Icons.flag_outlined,
      ),

      PropertyLocationField(
        value: _propertyLocation,
        enabled: !_saving &&
            _canManage &&
            !unsupportedExistingCity,
        requiredLocation: false,
        onChanged: _updatePropertyLocation,
      ),

      const SizedBox(height: 16),

      LocationVerificationStatus(
        point: _propertyLocation,
      ),

      const SizedBox(height: 14),

      const Text(
        'You may save an unverified property as a draft. '
        'Publication requires a verified location '
        'within Oroquieta City.',
        style: TextStyle(
          color: AppColors.sage,
          fontSize: 12,
          height: 1.6,
        ),
      ),
    ];
  }

'@

$source = Replace-Required `
    $source `
    '(?s)List<Widget> _locationInformation\(\) \{.*?(?=List<Widget> _pricingInformation\(\))' `
    $locationStage

# ==========================================
# 9. UPDATE REVIEW SECTION
# ==========================================

$source = Replace-Required `
    $source `
    "_reviewRow\('Location', _location\.text\.trim\(\)\)," `
    @'
_reviewRow('Location', _location.text.trim()),

        _reviewRow(
          'Barangay',
          _barangay.text.trim(),
        ),

        _reviewRow(
          'City',
          _city.text.trim(),
        ),

        _reviewRow(
          'Province',
          ServiceAreaConfig.province,
        ),
'@

# ==========================================
# 10. SAVE AND FORMAT
# ==========================================

try {
    $encoding = New-Object System.Text.UTF8Encoding($false)

    [System.IO.File]::WriteAllText(
        (Resolve-Path $path).Path,
        $source,
        $encoding
    )

    dart format $path

    if ($LASTEXITCODE -ne 0) {
        throw "Dart formatting failed."
    }

    Write-Host ""
    Write-Host "Oroquieta integration successful." -ForegroundColor Green
    Write-Host "Updated: $path"
    Write-Host "Backup: $backup"
    Write-Host ""
    Write-Host "Next: flutter analyze" -ForegroundColor Cyan
}
catch {
    Copy-Item $backup $path -Force

    Write-Host "Original file restored." -ForegroundColor Yellow

    throw
}
