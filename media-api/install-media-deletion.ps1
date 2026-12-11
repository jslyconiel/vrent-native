$ErrorActionPreference = "Stop"

Set-Location $PSScriptRoot

$path = ".\src\routes\media.cjs"

if (!(Test-Path $path)) {
    throw "Media routes file not found."
}

$source = Get-Content $path -Raw

$marker = "// PHASE 6.5.3 MEDIA DELETION"

if ($source.Contains($marker)) {
    Write-Host "Media deletion route already installed."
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

$route = @'

// PHASE 6.5.3 MEDIA DELETION

router.post(
  '/properties/:propertyId/items/:mediaId/delete',

  authenticate,

  requireVerifiedOwner,

  async (req, res) => {
    try {
      const {
        DELETION_POLICY,
      } = require(
        '../config/deletion-policy.cjs'
      );

      if (!DELETION_POLICY.enabled) {
        return res.status(503).json({
          success: false,

          code: 'DELETION_DISABLED',

          message:
            'Media deletion is temporarily unavailable.',
        });
      }

      const {
        requestMediaDeletion,
      } = require(
        '../services/media-deletion-service.cjs'
      );

      const media = await requestMediaDeletion({
        ownerId: req.user.uid,

        propertyId: req.params.propertyId,

        mediaId: req.params.mediaId,
      });

      res.set('Cache-Control', 'no-store');

      return res.status(202).json({
        success: true,

        media,
      });
    } catch (error) {
      return sendError(res, error);
    }
  },
);

'@

$backup = "$path.phase6-deletion.bak"

Copy-Item $path $backup -Force

$updated = $source.Insert(
    $matches[0].Index,
    $route + "`r`n"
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
Write-Host "Media deletion route installed." -ForegroundColor Green
Write-Host "Backup: $backup"