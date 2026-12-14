# Erzeugt aus den Original-Bildern in assets/games/<spiel>/ die Dateien, die Seiten wirklich laden:
#
#   card.jpg (z. B. 1920 x 1080)  ->  assets/games/<spiel>/card-960.jpg   Kartenbild der Spieleauswahl (960 px, JPEG 82 %)
#   icon.png (512 x 512, frei)    ->  <spiel>/favicon.png                  Tab-Icon (64 x 64, knapp zugeschnitten)
#                                 ->  <spiel>/icon-192.png                 App-Icon (Manifest)
#                                 ->  assets/games/<spiel>/icon-128.png    Icon auf der Karte in der Spieleauswahl
#
# Logo der Spieleauswahl (assets/brand/joystick.png, freigestellt – siehe scripts/freistellen.ps1):
#   ->  icons/favicon.png (64, Tab) · icons/icon-192.png (frei, Kopfleiste + Manifest)
#   ->  icons/icon-180.png (Apple, auf dunklem Grund) · icons/icon-512.png (Android „maskable“, dunkler Grund, mit Rand)
#
# Die Karten zeigen die Bilder nur etwa 400 px breit; so lädt die Seite gut 1 MB statt 4 MB.
# Die Icons werden auf das Motiv zugeschnitten (durchsichtiger Rand weg), damit sie im Tab möglichst groß wirken.
# Aufruf (nach neuen oder geänderten Bildern):  powershell -File scripts/spiel-bilder.ps1
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class AlphaBounds {
  // Kleinstes Rechteck, in dem Pixel sichtbar sind (Alpha > threshold)
  public static Rectangle Of(Bitmap src, int threshold) {
    var bmp = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, src.Width, src.Height);
    var data = bmp.LockBits(new Rectangle(0, 0, bmp.Width, bmp.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    var px = new byte[data.Stride * bmp.Height];
    Marshal.Copy(data.Scan0, px, 0, px.Length);
    bmp.UnlockBits(data);
    int minX = bmp.Width, minY = bmp.Height, maxX = -1, maxY = -1;
    for (int y = 0; y < bmp.Height; y++)
      for (int x = 0; x < bmp.Width; x++)
        if (px[y * data.Stride + x * 4 + 3] > threshold) {
          if (x < minX) minX = x; if (x > maxX) maxX = x;
          if (y < minY) minY = y; if (y > maxY) maxY = y;
        }
    int w = bmp.Width, h = bmp.Height;
    bmp.Dispose();
    return maxX < 0 ? new Rectangle(0, 0, w, h) : Rectangle.FromLTRB(minX, minY, maxX + 1, maxY + 1);
  }
}
'@

$root = Resolve-Path (Join-Path $PSScriptRoot '..')
$jpeg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$params = New-Object System.Drawing.Imaging.EncoderParameters 1
$params.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), 82L

function New-Canvas($w, $h) {
  $bmp = New-Object System.Drawing.Bitmap $w, $h, ([System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.Clear([System.Drawing.Color]::Transparent)
  return $bmp, $g
}

# Icon quadratisch auf das Motiv zuschneiden (mit etwas Rand) und auf $size x $size verkleinern;
# mit $bg auf diese Farbe statt durchsichtig
function Save-Icon($img, $box, $size, $margin, $file, $bg) {
  $side = [Math]::Max($box.Width, $box.Height) * (1 + 2 * $margin)
  $cx = $box.X + $box.Width / 2
  $cy = $box.Y + $box.Height / 2
  $src = New-Object System.Drawing.RectangleF ([float]($cx - $side / 2)), ([float]($cy - $side / 2)), ([float]$side), ([float]$side)
  $bmp, $g = New-Canvas $size $size
  if ($bg) { $g.Clear([System.Drawing.ColorTranslator]::FromHtml($bg)) }
  $dst = New-Object System.Drawing.RectangleF 0, 0, $size, $size
  $g.DrawImage($img, $dst, $src, [System.Drawing.GraphicsUnit]::Pixel)
  $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
  $g.Dispose(); $bmp.Dispose()
}

foreach ($dir in Get-ChildItem (Join-Path $root 'assets\games') -Directory) {
  $game = Join-Path $root $dir.Name
  $done = @()

  $card = Join-Path $dir.FullName 'card.jpg'
  if (Test-Path $card) {
    $img = [System.Drawing.Image]::FromFile($card)
    $w = 960
    $h = [int][Math]::Round($img.Height * $w / $img.Width)
    $bmp, $g = New-Canvas $w $h
    $g.DrawImage($img, 0, 0, $w, $h)
    $bmp.Save((Join-Path $dir.FullName 'card-960.jpg'), $jpeg, $params)
    $g.Dispose(); $bmp.Dispose(); $img.Dispose()
    $done += 'card-960.jpg'
  }

  $icon = Join-Path $dir.FullName 'icon.png'
  if ((Test-Path $icon) -and (Test-Path $game)) {
    $img = [System.Drawing.Bitmap]::FromFile($icon)
    $box = [AlphaBounds]::Of($img, 16)
    Save-Icon $img $box 64 0.02 (Join-Path $game 'favicon.png')
    Save-Icon $img $box 192 0.06 (Join-Path $game 'icon-192.png')
    Save-Icon $img $box 128 0.02 (Join-Path $dir.FullName 'icon-128.png')
    $img.Dispose()
    $done += 'favicon.png', 'icon-192.png', 'icon-128.png'
  }

  Write-Host "$($dir.Name): $($done -join ', ')"
}

# Logo der Spieleauswahl
$logo = Join-Path $root 'assets\brand\joystick.png'
if (Test-Path $logo) {
  $icons = Join-Path $root 'icons'
  $img = [System.Drawing.Bitmap]::FromFile($logo)
  $box = [AlphaBounds]::Of($img, 16)
  Save-Icon $img $box 64 0.02 (Join-Path $icons 'favicon.png')
  Save-Icon $img $box 192 0.04 (Join-Path $icons 'icon-192.png')
  Save-Icon $img $box 180 0.12 (Join-Path $icons 'icon-180.png') '#140d0a'
  # „maskable“: Android schneidet bis zu 20 % weg – Motiv nur in der Mitte
  Save-Icon $img $box 512 0.32 (Join-Path $icons 'icon-512.png') '#140d0a'
  $img.Dispose()
  Write-Host 'Logo: icons/favicon.png, icon-192.png, icon-180.png, icon-512.png'
}
