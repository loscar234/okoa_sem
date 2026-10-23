# OKOA SEM - Launcher Icon Generator Script
# Generates Android adaptive and legacy launcher icons from assets/branding/okoa_sem_icon.png
# Ensures safe-area compliance (<= 66dp diameter within 108dp canvas) for all launcher mask shapes.

param (
    [string]$SourcePath = "assets/branding/okoa_sem_icon.png",
    [string]$ResDir = "android/app/src/main/res"
)

Add-Type -AssemblyName System.Drawing

# Resolve paths to absolute paths for GDI+
$SourceFullPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $SourcePath))
$ResFullPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $ResDir))

if (-not (Test-Path $SourceFullPath)) {
    Write-Error "Source icon not found at $SourceFullPath"
    exit 1
}

$srcBmp = [System.Drawing.Bitmap]::FromFile($SourceFullPath)
Write-Host "Loaded source image: $($srcBmp.Width)x$($srcBmp.Height)"

# 1. Extract Crest (graduation cap, shield, checkmark, clock, and glowing arc)
# Excluding the text 'OKOA SEM' below row 795
$cropW = 920
$cropH = 660
$cropX = 169
$cropY = 135

$crestIsolated = New-Object System.Drawing.Bitmap($cropW, $cropH, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($y = 0; $y -lt $cropH; $y++) {
    $srcY = $cropY + $y
    for ($x = 0; $x -lt $cropW; $x++) {
        $srcX = $cropX + $x
        if ($srcY -ge 795) {
            # Strictly exclude text below Y=795
            $crestIsolated.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
            continue
        }
        $c = $srcBmp.GetPixel($srcX, $srcY)
        $r = [double]$c.R
        $g = [double]$c.G
        $b = [double]$c.B
        $brightness = [Math]::Max($r, [Math]::Max($g, $b))

        if ($brightness -le 18.0) {
            $crestIsolated.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 0, 0, 0))
        } elseif ($brightness -ge 65.0) {
            $crestIsolated.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]$r, [int]$g, [int]$b))
        } else {
            $alpha = [int](($brightness - 18.0) / (65.0 - 18.0) * 255.0)
            $crestIsolated.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, [int]$r, [int]$g, [int]$b))
        }
    }
}

# 2. Render 1024x1024 Master Foreground Asset
$canvasSize = 1024
$fgMaster = New-Object System.Drawing.Bitmap($canvasSize, $canvasSize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$gFg = [System.Drawing.Graphics]::FromImage($fgMaster)
$gFg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$gFg.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
$gFg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$gFg.Clear([System.Drawing.Color]::Transparent)

# Safe area: 66/108 of 1024 is ~625px diameter (radius 313px)
# Target crest dimensions: 500w x 359h (diagonal radius = ~300px <= 313px safe zone)
$targetW = 500
$targetH = [int](660.0 * ($targetW / 920.0))
$targetX = [int](($canvasSize - $targetW) / 2)
$targetY = [int](($canvasSize - $targetH) / 2)

$destRect = New-Object System.Drawing.Rectangle($targetX, $targetY, $targetW, $targetH)
$srcRect = New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)
$gFg.DrawImage($crestIsolated, $destRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
$gFg.Dispose()

$fgMasterPath = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) "assets/branding/okoa_sem_foreground.png"))
$fgMaster.Save($fgMasterPath, [System.Drawing.Imaging.ImageFormat]::Png)
Write-Host "Created master foreground: $fgMasterPath"

# 3. Create colors.xml
$colorsDir = Join-Path $ResFullPath "values"
if (-not (Test-Path $colorsDir)) { New-Item -ItemType Directory -Force -Path $colorsDir | Out-Null }
$colorsXml = @"
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#08080D</color>
</resources>
"@
Set-Content -Path (Join-Path $colorsDir "colors.xml") -Value $colorsXml -Encoding UTF8
Write-Host "Created $colorsDir/colors.xml"

# 4. Create mipmap-anydpi-v26 adaptive icon XMLs
$anyDpiDir = Join-Path $ResFullPath "mipmap-anydpi-v26"
if (-not (Test-Path $anyDpiDir)) { New-Item -ItemType Directory -Force -Path $anyDpiDir | Out-Null }

$adaptiveXml = @"
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
"@

Set-Content -Path (Join-Path $anyDpiDir "ic_launcher.xml") -Value $adaptiveXml -Encoding UTF8
Set-Content -Path (Join-Path $anyDpiDir "ic_launcher_round.xml") -Value $adaptiveXml -Encoding UTF8
Write-Host "Created adaptive icon definitions in $anyDpiDir"

# 5. Density Definitions
# Density -> (Foreground Size, Legacy Size)
$densities = @{
    "mipmap-mdpi"    = @{ Fg = 108; Legacy = 48 }
    "mipmap-hdpi"    = @{ Fg = 162; Legacy = 72 }
    "mipmap-xhdpi"   = @{ Fg = 216; Legacy = 96 }
    "mipmap-xxhdpi"  = @{ Fg = 324; Legacy = 144 }
    "mipmap-xxxhdpi" = @{ Fg = 432; Legacy = 192 }
}

$brandBgColor = [System.Drawing.Color]::FromArgb(255, 8, 8, 13)

foreach ($entry in $densities.GetEnumerator()) {
    $dirName = $entry.Key
    $fgSize = $entry.Value.Fg
    $legacySize = $entry.Value.Legacy
    $targetDir = Join-Path $ResFullPath $dirName

    if (-not (Test-Path $targetDir)) { New-Item -ItemType Directory -Force -Path $targetDir | Out-Null }

    # A. Adaptive Foreground: $fgSize x $fgSize (transparent background, centered crest)
    $fgBmp = New-Object System.Drawing.Bitmap($fgSize, $fgSize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $g = [System.Drawing.Graphics]::FromImage($fgBmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.Clear([System.Drawing.Color]::Transparent)
    $g.DrawImage($fgMaster, (New-Object System.Drawing.Rectangle(0, 0, $fgSize, $fgSize)), (New-Object System.Drawing.Rectangle(0, 0, $canvasSize, $canvasSize)), [System.Drawing.GraphicsUnit]::Pixel)
    $g.Dispose()

    $fgPath = [System.IO.Path]::GetFullPath((Join-Path $targetDir "ic_launcher_foreground.png"))
    $fgBmp.Save($fgPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $fgBmp.Dispose()

    # B. Legacy Icon: $legacySize x $legacySize with #08080D background and crest scaled to fill ~72%
    $legacyBmp = New-Object System.Drawing.Bitmap($legacySize, $legacySize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $gLeg = [System.Drawing.Graphics]::FromImage($legacyBmp)
    $gLeg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $gLeg.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $gLeg.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $gLeg.Clear($brandBgColor)

    # Scale crest: Legacy icon displays the crest centered
    $legCrestW = [int]($legacySize * 0.72)
    $legCrestH = [int](660.0 * ($legCrestW / 920.0))
    $legCrestX = [int](($legacySize - $legCrestW) / 2)
    $legCrestY = [int](($legacySize - $legCrestH) / 2)
    $gLeg.DrawImage($crestIsolated, (New-Object System.Drawing.Rectangle($legCrestX, $legCrestY, $legCrestW, $legCrestH)), (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
    $gLeg.Dispose()

    $legacyPath = [System.IO.Path]::GetFullPath((Join-Path $targetDir "ic_launcher.png"))
    $legacyBmp.Save($legacyPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $legacyBmp.Dispose()

    # C. Legacy Round Icon: $legacySize x $legacySize with circular #08080D background
    $roundBmp = New-Object System.Drawing.Bitmap($legacySize, $legacySize, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $gRnd = [System.Drawing.Graphics]::FromImage($roundBmp)
    $gRnd.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $gRnd.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $gRnd.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $gRnd.Clear([System.Drawing.Color]::Transparent)

    # Draw circular dark background
    $brush = New-Object System.Drawing.SolidBrush($brandBgColor)
    $gRnd.FillEllipse($brush, 0, 0, $legacySize, $legacySize)
    $brush.Dispose()

    # Draw crest inside circle
    $rndCrestW = [int]($legacySize * 0.65)
    $rndCrestH = [int](660.0 * ($rndCrestW / 920.0))
    $rndCrestX = [int](($legacySize - $rndCrestW) / 2)
    $rndCrestY = [int](($legacySize - $rndCrestH) / 2)
    $gRnd.DrawImage($crestIsolated, (New-Object System.Drawing.Rectangle($rndCrestX, $rndCrestY, $rndCrestW, $rndCrestH)), (New-Object System.Drawing.Rectangle(0, 0, $cropW, $cropH)), [System.Drawing.GraphicsUnit]::Pixel)
    $gRnd.Dispose()

    $roundPath = [System.IO.Path]::GetFullPath((Join-Path $targetDir "ic_launcher_round.png"))
    $roundBmp.Save($roundPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $roundBmp.Dispose()

    Write-Host "Generated resources in $dirName (Fg: ${fgSize}x${fgSize}, Legacy: ${legacySize}x${legacySize})"
}

$fgMaster.Dispose()
$crestIsolated.Dispose()
$srcBmp.Dispose()

Write-Host "All Android launcher icons and adaptive resources successfully generated!"
