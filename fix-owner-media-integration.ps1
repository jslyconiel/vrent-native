
$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

$files = @(
    Get-ChildItem .\lib -Recurse `
        -Filter owner_properties_screen.dart
)

if ($files.Count -ne 1) {
    throw "Expected exactly one owner properties screen."
}

$path = $files[0].FullName

$source = Get-Content $path -Raw

$backup = "$path.phase6-media.bak"

Copy-Item $path $backup -Force

# ========================================
# FIX IMPORTS
# ========================================

$source = $source.Replace(
    "import '../../media/screens/owner_media_screen.dart';",
    "import 'package:vrent/features/media/screens/owner_media_screen.dart';"
)

$source = $source.Replace(
    "import '../../media/widgets/manage_property_media_button.dart';",
    "import 'package:vrent/features/media/widgets/manage_property_media_button.dart';"
)

# ========================================
# REMOVE INCORRECT GLOBAL METHOD
# ========================================

$pattern = '(?ms)^Future<void> _openMediaManager\(Room room\) async \{.*?^\}\s*'

$source = [regex]::Replace(
    $source,
    $pattern,
    ''
)

# ========================================
# INSERT METHOD INSIDE STATE CLASS
# ========================================

$classPattern = 'class\s+_OwnerPropertiesScreenState\s+extends\s+State\s*<\s*OwnerPropertiesScreen\s*>\s*\{'

$classMatch = [regex]::Match(
    $source,
    $classPattern
)

if (!$classMatch.Success) {
    throw "Owner state class not found."
}

$marker = $classMatch.Value
$method = @'

  bool _canOpenMedia(Room room) {
    return widget.user.role == UserRole.owner &&
        !widget.user.isSuspended &&
        room.ownerId == widget.user.uid &&
        !_busy.contains(room.id);
  }

  Future<void> _openMediaManager(Room room) async {
    if (!mounted || !_canOpenMedia(room)) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => OwnerMediaScreen(
          user: widget.user,
          room: room,
        ),
      ),
    );
  }

'@


if (!$source.Contains('bool _canOpenMedia(Room room)')) {
    $source = $source.Replace(
        $marker,
        $marker + "`r`n" + $method
    )
}

# ========================================
# ADD POPUP MENU ACTION
# ========================================

$menuAction = @'
case 'media':
                            _openMediaManager(room);
                            break;
                          
'@

if (!$source.Contains("case 'media':")) {
    if (!$source.Contains("case 'publish':")) {
        throw "Popup menu action not found."
    }

    $source = $source.Replace(
        "case 'publish':",
        $menuAction + "case 'publish':"
    )
}

# ========================================
# ADD POPUP MENU ITEM
# ========================================

$menuItem = @'
PopupMenuItem(
                          value: 'media',
                          enabled: _canOpenMedia(room),
                          child: const Text('Manage media'),
                        ),

                        
'@

$menuPattern = '(?m)^(\s*)PopupMenuItem\(\s*\r?\n\s*value: ''publish'','

if (!$source.Contains("value: 'media',")) {
    $foundMatches = [regex]::Matches(
        $source,
        $menuPattern
    )

    if ($foundMatches.Count -ne 1) {
        throw "Expected exactly one publish menu item."
    }

    $index = $foundMatches[0].Index

    $source = $source.Insert(
        $index,
        "`r`n" + $menuItem
    )
}

# ========================================
# ADD MAIN MANAGE MEDIA BUTTON
# ========================================

$button = @'
ManagePropertyMediaButton(
                  onPressed: _canOpenMedia(room)
                      ? () => _openMediaManager(room)
                      : null,
                ),

                const SizedBox(height: 10),

                
'@

$buttonPattern = '(?m)^(\s*)PremiumButton\(\s*\r?\n\s*label: room\.isPublished'

if (!$source.Contains('ManagePropertyMediaButton(')) {
    $foundMatches = [regex]::Matches(
        $source,
        $buttonPattern
    )

    if ($foundMatches.Count -ne 1) {
        throw "Expected exactly one publish button."
    }

    $index = $foundMatches[0].Index

    $source = $source.Insert(
        $index,
        "`r`n" + $button
    )
}

# ========================================
# SAVE CORRECTED FILE
# ========================================

$utf8 = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText(
    $path,
    $source,
    $utf8
)

dart format $path

if ($LASTEXITCODE -ne 0) {
    Copy-Item $backup $path -Force

    throw "Formatting failed. Original file restored."
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "OWNER MEDIA INTEGRATION COMPLETED" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green

Write-Host "Updated file: $path"
Write-Host "Backup file: $backup"
Write-Host ""

flutter analyze
