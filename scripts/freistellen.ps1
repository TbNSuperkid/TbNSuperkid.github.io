# Stellt ein Motiv auf (fast) einfarbigem dunklem Grund frei:
# Flutfüllung vom Rand aus über alles, was dem Grund ähnelt; dort Alpha weich nach Farbabstand,
# Farbe vom Grund „entmischt“, damit kein dunkler Saum bleibt. Alles innerhalb des Umrisses bleibt deckend.
# Funktioniert, wenn das Motiv einen klaren Umriss hat (z. B. der Leuchtrand beim Joystick).
# Aufruf:  powershell -File scripts/freistellen.ps1 -In bild.png -Out assets/brand/joystick.png
#          (-Lo / -Hi: Farbabstand, ab dem ein Pixel anfängt bzw. ganz zum Motiv gehört)
param([string]$In, [string]$Out, [int]$Lo = 22, [int]$Hi = 90)
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
public static class Cutout {
  public static Bitmap Run(Bitmap src, int lo, int hi) {
    int w = src.Width, h = src.Height;
    var bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
    using (var g = Graphics.FromImage(bmp)) g.DrawImage(src, 0, 0, w, h);
    var r = new Rectangle(0, 0, w, h);
    var d = bmp.LockBits(r, ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    var px = new byte[d.Stride * h];
    Marshal.Copy(d.Scan0, px, 0, px.Length);
    // Grundfarbe: Mittel der Randpixel
    double bb = 0, bg = 0, br = 0; int n = 0;
    for (int x = 0; x < w; x++) foreach (int y in new[] { 0, h - 1 }) { int i = y * d.Stride + x * 4; bb += px[i]; bg += px[i + 1]; br += px[i + 2]; n++; }
    for (int y = 0; y < h; y++) foreach (int x in new[] { 0, w - 1 }) { int i = y * d.Stride + x * 4; bb += px[i]; bg += px[i + 1]; br += px[i + 2]; n++; }
    bb /= n; bg /= n; br /= n;
    Func<int, double> dist = i => Math.Sqrt(Math.Pow(px[i] - bb, 2) + Math.Pow(px[i + 1] - bg, 2) + Math.Pow(px[i + 2] - br, 2));
    // Flutfüllung vom Rand über grundähnliche Pixel
    var outside = new bool[w * h];
    var q = new Queue<int>();
    Action<int, int> push = (x, y) => {
      if (x < 0 || y < 0 || x >= w || y >= h) return;
      int k = y * w + x; if (outside[k]) return;
      if (dist(y * d.Stride + x * 4) >= hi) return;
      outside[k] = true; q.Enqueue(k);
    };
    for (int x = 0; x < w; x++) { push(x, 0); push(x, h - 1); }
    for (int y = 0; y < h; y++) { push(0, y); push(w - 1, y); }
    while (q.Count > 0) { int k = q.Dequeue(); int x = k % w, y = k / w; push(x + 1, y); push(x - 1, y); push(x, y + 1); push(x, y - 1); }
    for (int y = 0; y < h; y++) for (int x = 0; x < w; x++) {
      int i = y * d.Stride + x * 4;
      if (!outside[y * w + x]) { px[i + 3] = 255; continue; }
      double t = Math.Max(0, Math.Min(1, (dist(i) - lo) / (double)(hi - lo)));
      double a = t * t * (3 - 2 * t);
      if (a <= 0.001) { px[i] = px[i + 1] = px[i + 2] = px[i + 3] = 0; continue; }
      px[i] = (byte)Math.Max(0, Math.Min(255, bb + (px[i] - bb) / a));
      px[i + 1] = (byte)Math.Max(0, Math.Min(255, bg + (px[i + 1] - bg) / a));
      px[i + 2] = (byte)Math.Max(0, Math.Min(255, br + (px[i + 2] - br) / a));
      px[i + 3] = (byte)Math.Round(a * 255);
    }
    Marshal.Copy(px, 0, d.Scan0, px.Length);
    bmp.UnlockBits(d);
    return bmp;
  }
}
'@
$src = [System.Drawing.Bitmap]::FromFile($In)
$res = [Cutout]::Run($src, $Lo, $Hi)
$src.Dispose()
$res.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$res.Dispose()
