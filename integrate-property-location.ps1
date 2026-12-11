
$ErrorActionPreference = "Stop"

Set-Location D:\vrent_native

$files = @(
    Get-ChildItem .\lib -Recurse `
        -Filter "property_form_screen.dart"
)

if ($files.Count -ne 1) {
    throw "Expected exactly one property form file."
}

$path = $files[0].FullName

$content = [System.IO.File]::ReadAllText($path)

if ($content.Contains("PropertyLocationField(")) {
    throw "Location picker may already be integrated."
}

function Replace-Required {
    param(
        [string]$Source,
        [string]$Pattern,
        [string]$Replacement
    )

    $regex = [regex]::new($Pattern)

    if ($regex.Matches($Source).Count -ne 1) {
        throw "Expected exactly one match: $Pattern"
    }

    return $regex.Replace(
        $Source,
        [System.Text.RegularExpressions.MatchEvaluator]{
            param($match)
            return $Replacement
        },
        1
    )
}

# 1. Add imports

$imports = @'
import 'package:vrent/features/maps/models/geo_point.dart';
import 'package:vrent/features/maps/widgets/property_location_field.dart';

'@

$content = $imports + $content

# 2. Add location state and restore existing coordinates

$locationState = @'
  GeoPoint? _selectedPropertyLocation;

  bool _propertyLocationChanged = false;

  GeoPoint? get _propertyLocation {
    if (_propertyLocationChanged) {
      return _selectedPropertyLocation;
    }

    final room = widget.room;

    if (room == null) return null;

    final point = GeoPoint(
      latitude: room.latitude,
      longitude: room.longitude,
    );

    return point.hasLocation ? point : null;
  }

  void _updatePropertyLocation(GeoPoint? point) {
    if (_saving) return;

    if (point != null && !point.hasLocation) {
      _message('Invalid property coordinates.');
      return;
    }

    setState(() {
      _propertyLocationChanged = true;
      _selectedPropertyLocation = point;
    });
  }

  List<Widget> _locationInformation() {
'@

$content = Replace-Required `
    -Source $content `
    -Pattern 'List<Widget>\s+_locationInformation\(\)\s*\{' `
    -Replacement $locationState

# 3. Replace the old map placeholder

$locationField = @'
PropertyLocationField(
        value: _propertyLocation,
        enabled: !_saving && _canManage,
        requiredLocation: false,
        onChanged: _updatePropertyLocation,
      ),
'@

$content = Replace-Required `
    -Source $content `
    -Pattern "(?s)const Text\(\s*'Interactive map pin selection will be added '\s*'during the location and maps phase\.',\s*style: TextStyle\([^)]*\),\s*\)," `
    -Replacement $locationField

# 4. Save selected coordinates

$content = Replace-Required `
    -Source $content `
    -Pattern 'latitude:\s*previous\?\.latitude\s*\?\?\s*0,' `
    -Replacement 'latitude: _propertyLocation?.latitude ?? 0,'

$content = Replace-Required `
    -Source $content `
    -Pattern 'longitude:\s*previous\?\.longitude\s*\?\?\s*0,' `
    -Replacement 'longitude: _propertyLocation?.longitude ?? 0,'

# 5. Add coordinates to the listing review

$review = @'
_reviewRow('Location', _location.text.trim()),

        _reviewRow(
          'Map location',
          _propertyLocation?.formattedCoordinates ??
              'Not pinned',
        ),
'@

$content = Replace-Required `
    -Source $content `
    -Pattern "_reviewRow\('Location',\s*_location\.text\.trim\(\)\)," `
    -Replacement $review

# 6. Back up the original file

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

$backup = "$path.$timestamp.phase7.bak"

Copy-Item $path $backup

# 7. Write the updated file

[System.IO.File]::WriteAllText(
    $path,
    $content,
    [System.Text.UTF8Encoding]::new($false)
)

# 8. Format the updated Dart file

dart format $path

if ($LASTEXITCODE -ne 0) {
    Copy-Item $backup $path -Force
    throw "Formatting failed. Original file restored."
}

Write-Host ""
Write-Host "====================================" -ForegroundColor Green
Write-Host "PROPERTY LOCATION INTEGRATED" -ForegroundColor Green
Write-Host "====================================" -ForegroundColor Green
Write-Host ""
Write-Host "Updated file: $path"
Write-Host "Backup: $backup"
Write-Host ""
Write-Host "Run flutter analyze next."
