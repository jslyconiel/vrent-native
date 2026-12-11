$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

$path = ".\src\routes\media.cjs"

if (!(Test-Path $path)) {
    throw "Media routes file not found."
}

$source = Get-Content $path -Raw

$marker = "// PHASE 6.5.3 MEDIA MANAGEMENT"

if ($source.Contains($marker)) {
    Write-Host "Media management routes already installed."
    exit 0
}

$pattern = '(?m)^module\.exports\s*=\s*router\s*;'

$matches = [regex]::Matches(
    $source,
    $pattern
)

if ($matches.Count -ne 1) {
    throw "Expected exactly one router export."
}

$routes = @'

// PHASE 6.5.3 MEDIA MANAGEMENT

const {
  updateMediaCaption,
  setCoverPhotograph,
  getMediaViewingUrl,
} = require(
  '../services/media-management-service.cjs'
);

// UPDATE CAPTION

router.post(
  '/properties/:propertyId/items/:mediaId/caption',
  authenticate,
  requireVerifiedOwner,
  async (req, res) => {
    try {
      const media = await updateMediaCaption({
        ownerId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,

        caption: req.body?.caption,
      });

      res.set('Cache-Control', 'no-store');

      return res.json({
        success: true,
        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

// SET COVER PHOTOGRAPH

router.post(
  '/properties/:propertyId/items/:mediaId/cover',
  authenticate,
  requireVerifiedOwner,
  async (req, res) => {
    try {
      const media = await setCoverPhotograph({
        ownerId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,
      });

      res.set('Cache-Control', 'no-store');

      return res.json({
        success: true,
        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

// PRIVATE VIEWING URL

router.get(
  '/properties/:propertyId/items/:mediaId/view-url',
  authenticate,
  async (req, res) => {
    try {
      const media = await getMediaViewingUrl({
        userId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,
      });

      res.set('Cache-Control', 'no-store');

      return res.json({
        success: true,
        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

'@

$backup = "$path.phase6-management.bak"

Copy-Item $path $backup -Force

$index = $matches[0].Index

$updated = $source.Insert(
    $index,
    $routes + "`r`n"
)

$utf8 = New-Object System.Text.UTF8Encoding($false)

[System.IO.File]::WriteAllText(
    (Join-Path $PWD.Path "src\routes\media.cjs"),
    $updated,
    $utf8
)

node --check $path

if ($LASTEXITCODE -ne 0) {
    Copy-Item $backup $path -Force

    throw "Syntax validation failed. Backup restored."
}

Write-Host ""
Write-Host "Media management routes installed." -ForegroundColor Green
Write-Host "Backup: $backup"