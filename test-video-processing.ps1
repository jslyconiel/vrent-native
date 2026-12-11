
$ErrorActionPreference = "Stop"

$Root = $PSScriptRoot
$TestDirectory = Join-Path $Root "test-media"

New-Item `
    -ItemType Directory `
    -Force `
    -Path $TestDirectory | Out-Null

$InputVideo = Join-Path `
    $TestDirectory "original_walkthrough.mp4"

$OutputVideo = Join-Path `
    $TestDirectory "processed_walkthrough.mp4"

function Assert-Success {
    param([string]$Message)

    if ($LASTEXITCODE -ne 0) {
        throw "$Message failed."
    }

    Write-Host "[PASS] $Message" `
        -ForegroundColor Green
}

Write-Host ""
Write-Host "VRENT VIDEO PROCESSING TEST" `
    -ForegroundColor Cyan

if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    throw "FFmpeg is not installed."
}

if (-not (Get-Command ffprobe -ErrorAction SilentlyContinue)) {
    throw "FFprobe is not installed."
}

Write-Host ""
Write-Host "1. Generating sample video..."

& ffmpeg `
    -hide_banner `
    -loglevel error `
    -y `
    -f lavfi `
    -i "testsrc2=size=1920x1080:rate=30" `
    -t 10 `
    -c:v libx264 `
    -pix_fmt yuv420p `
    -movflags +faststart `
    $InputVideo

Assert-Success "Sample video generation"

Write-Host ""
Write-Host "2. Processing video..."

& ffmpeg `
    -hide_banner `
    -loglevel error `
    -nostdin `
    -y `
    -i $InputVideo `
    -map 0:v:0 `
    -map_metadata -1 `
    -map_chapters -1 `
    -vf "scale=1280:720:force_original_aspect_ratio=decrease:force_divisible_by=2" `
    -c:v libx264 `
    -preset fast `
    -crf 24 `
    -pix_fmt yuv420p `
    -r 30 `
    -movflags +faststart `
    $OutputVideo

Assert-Success "Video transcoding"

Write-Host ""
Write-Host "3. Inspecting processed video..."

$ProbeOutput = & ffprobe `
    -v error `
    -show_format `
    -show_streams `
    -of json `
    $OutputVideo

Assert-Success "Video metadata inspection"

$Metadata = ($ProbeOutput -join "`n") |
    ConvertFrom-Json

$Video = $Metadata.streams |
    Where-Object {
        $_.codec_type -eq "video"
    } |
    Select-Object -First 1

if (-not $Video) {
    throw "Processed video stream is missing."
}

if ($Video.codec_name -ne "h264") {
    throw "Unexpected video codec."
}

if ($Video.width -ne 1280) {
    throw "Unexpected video width."
}

if ($Video.height -ne 720) {
    throw "Unexpected video height."
}

if ($Video.pix_fmt -ne "yuv420p") {
    throw "Unexpected pixel format."
}

$Duration = [double]::Parse(
    $Metadata.format.duration,
    [System.Globalization.CultureInfo]::InvariantCulture
)

if ($Duration -lt 9.5 -or $Duration -gt 10.5) {
    throw "Unexpected video duration."
}

$OriginalSize = (Get-Item $InputVideo).Length
$ProcessedSize = (Get-Item $OutputVideo).Length

if ($ProcessedSize -le 0) {
    throw "Processed video is empty."
}

if ($ProcessedSize -gt 100MB) {
    throw "Processed video exceeds maximum size."
}

$Checksum = (
    Get-FileHash `
        -Path $OutputVideo `
        -Algorithm SHA256
).Hash.ToLowerInvariant()

Write-Host ""
Write-Host "======================================"
Write-Host "VIDEO PROCESSING RESULTS"
Write-Host "======================================"

Write-Host "Codec:        $($Video.codec_name)"
Write-Host "Resolution:   $($Video.width)x$($Video.height)"
Write-Host "Pixel format: $($Video.pix_fmt)"
Write-Host "Duration:     $Duration seconds"

Write-Host (
    "Original:     {0:N2} MiB" -f
    ($OriginalSize / 1MB)
)

Write-Host (
    "Processed:    {0:N2} MiB" -f
    ($ProcessedSize / 1MB)
)

Write-Host "SHA256:       $Checksum"

Write-Host ""
Write-Host "ALL LOCAL VIDEO CHECKS PASSED" `
    -ForegroundColor Green

Write-Host ""
Write-Host "Output: $OutputVideo"

Write-Host "No cloud files were uploaded."
Write-Host "Keep media feature flags disabled."
