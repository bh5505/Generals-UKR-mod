# AirfieldReskin.ps1 - A-30 airfield re-skin pass (texture-only, no INI/W3D changes).
# De-olives the UKRF1AIR family (GLA donor hue -> neutral warm gray), then adds improvised
# wear: oil stains, concrete patch rectangles, tyre-black streaks, dirt/rain streaks,
# faded markings. Alpha bytes preserved exactly. Deterministic seed per base texture name
# so day/damaged/snow variants keep aligned patches.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\AirfieldReskin.ps1
# Idempotency note: NOT idempotent - run once on the shipped files. Backups land in
# mod\work\airfield-reskin\backup-orig\ (outside Art\Textures: CheckShipHygiene rejects .bak there).

. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'

$root = 'C:\Users\libby\Default Project'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$workDir = Join-Path $root 'mod\work\airfield-reskin'
$backupDir = Join-Path $workDir 'backup-orig'
if (-not (Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir -Force | Out-Null }

$src = @'
using System;
public static class AirfieldKernel {
  static uint Hash(uint x, uint y, uint s) {
    uint h = x * 374761393u + y * 668265263u + s * 1274126177u;
    h = (h ^ (h >> 13)) * 1103515245u;
    h = h ^ (h >> 16);
    return h;
  }
  static double H01(uint x, uint y, uint s) { return (Hash(x, y, s) & 0xFFFFFFu) / 16777215.0; }
  static double VNoise(double u, double v, double freq, uint s) {
    double fu = u * freq, fv = v * freq;
    int x0 = (int)fu; int y0 = (int)fv;
    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
    double tx = fu - x0; double ty = fv - y0;
    double a = H01((uint)x0, (uint)y0, s);
    double b = H01((uint)(x0 + 1), (uint)y0, s);
    double c = H01((uint)x0, (uint)(y0 + 1), s);
    double d = H01((uint)(x0 + 1), (uint)(y0 + 1), s);
    double top = a + (b - a) * tx;
    double bot = c + (d - c) * tx;
    return top + (bot - top) * ty;
  }
  static double Fbm(double u, double v, double freq, uint s) {
    return 0.65 * VNoise(u, v, freq, s) + 0.35 * VNoise(u, v, freq * 2.7, s + 101u);
  }
  // modes: 0 tarmac, 1 building, 2 wall, 3 tower, 4 railing
  public static void Transform(int[] px, int w, int h, int mode, int seedI) {
    uint seed = (uint)seedI;
    uint rng = seed * 2654435761u + 7u;
    double uScale = 1.0 / w, vScale = 1.0 / h;
    int nRects = 0;
    if (mode == 0) nRects = 12; else if (mode == 1) nRects = 6; else if (mode == 2) nRects = 3; else if (mode == 3) nRects = 2;
    int[] rx0 = new int[nRects], ry0 = new int[nRects], rw = new int[nRects], rh = new int[nRects];
    double[] rf = new double[nRects];
    for (int i = 0; i < nRects; i++) {
      rng = rng * 1664525u + 1013904223u; double a1 = (rng >> 8) & 0xFFFF; a1 /= 65535.0;
      rng = rng * 1664525u + 1013904223u; double a2 = (rng >> 8) & 0xFFFF; a2 /= 65535.0;
      rng = rng * 1664525u + 1013904223u; double a3 = (rng >> 8) & 0xFFFF; a3 /= 65535.0;
      rng = rng * 1664525u + 1013904223u; double a4 = (rng >> 8) & 0xFFFF; a4 /= 65535.0;
      rw[i] = (int)(w * (0.05 + 0.07 * a1)); rh[i] = (int)(h * (0.07 + 0.12 * a2));
      rx0[i] = (int)(0.08 * w + a3 * (0.84 * w - rw[i]));
      ry0[i] = (int)(0.08 * h + a4 * (0.82 * h - rh[i]));
      rng = rng * 1664525u + 1013904223u; double a5 = (rng >> 8) & 0xFFFF; a5 /= 65535.0;
      rf[i] = 0.88 + 0.24 * a5;
    }
    int nBands = (mode == 0) ? 5 : 0;
    double[] bandY = new double[5]; double[] bandT = new double[5];
    for (int i = 0; i < nBands; i++) {
      rng = rng * 1664525u + 1013904223u; double a1 = (rng >> 8) & 0xFFFF; a1 /= 65535.0;
      rng = rng * 1664525u + 1013904223u; double a2 = (rng >> 8) & 0xFFFF; a2 /= 65535.0;
      bandY[i] = 0.12 + 0.76 * a1;
      bandT[i] = 0.02 + 0.03 * a2;
    }
    double stainThresh = (mode == 0) ? 0.72 : 0.76;
    double stainFloor = (mode == 0) ? 0.50 : 0.72;
    bool streaks = (mode == 1 || mode == 2 || mode == 3);
    for (int y = 0; y < h; y++) {
      double v = y * vScale;
      double vmask = streaks ? Math.Pow(1.0 - v, 1.2) : 0.0;
      for (int x = 0; x < w; x++) {
        int i = y * w + x;
        int argb = px[i];
        int a = (argb >> 24) & 0xFF;
        if (a < 10) continue;
        int r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
        double u = x * uScale;
        double L = 0.299 * r + 0.587 * g + 0.114 * b;
        bool isWhite = (r > 180 && g > 180 && b > 180);
        bool isYellow = (r > 180 && g > 140 && b < 90);
        bool isBlue = (b > r + 40 && b > g + 30);
        bool isMarking = isWhite || isYellow || isBlue;
        bool isOlive = !isMarking && g > r + 8 && g > b + 25;
        double nr, ng, nb;
        if (isMarking) {
          double f = 0.18; // sun-faded paint: pull markings toward their own luminance
          nr = r + (L - r) * f; ng = g + (L - g) * f; nb = b + (L - b) * f;
        } else if (isOlive) {
          nr = Math.Min(255.0, L * 1.10); ng = Math.Min(255.0, L * 0.97); nb = Math.Min(255.0, L * 0.84);
        } else {
          nr = Math.Min(255.0, L * 1.04); ng = Math.Min(255.0, L * 0.995); nb = Math.Min(255.0, L * 0.90);
        }
        double mult = 1.0;
        // dust variation (half strength on markings)
        double dust = Fbm(u, v, 5.0, seed + 3u);
        mult *= isMarking ? (0.93 + 0.14 * dust) : (0.86 + 0.28 * dust);
        // oil / scorch stains
        double st = Fbm(u, v, 3.0, seed + 11u);
        if (st > stainThresh) {
          double k = (st - stainThresh) / (1.0 - stainThresh);
          mult *= stainFloor + (1.0 - stainFloor) * (1.0 - k);
        }
        // rain/dirt streaks on walls and tower (stronger toward the top)
        if (streaks) {
          double col = VNoise(u, 0.5, 26.0, seed + 7u);
          mult *= 1.0 - 0.20 * col * vmask;
        }
        // tyre-black bands on tarmac, wobbled by noise
        if (mode == 0) {
          for (int bi = 0; bi < nBands; bi++) {
            double wob = 0.015 * (VNoise(u, bi, 8.0, seed + 31u) - 0.5);
            double dv = Math.Abs(v - (bandY[bi] + wob));
            if (dv < bandT[bi] * 0.5) mult *= 0.55 + 0.25 * VNoise(u * 4.0, bi, 12.0, seed + 37u);
          }
        }
        // railing: overall darken + rust blotches
        if (mode == 4) {
          mult *= 0.85;
          if (Fbm(u, v, 7.0, seed + 21u) > 0.68) { nr *= 1.40; ng *= 0.80; nb *= 0.55; mult *= 0.9; }
        }
        nr *= mult; ng *= mult; nb *= mult;
        // concrete patch rectangles with a darker border
        for (int ri = 0; ri < nRects; ri++) {
          if (x >= rx0[ri] && x < rx0[ri] + rw[ri] && y >= ry0[ri] && y < ry0[ri] + rh[ri]) {
            bool border = (x == rx0[ri] || x == rx0[ri] + rw[ri] - 1 || y == ry0[ri] || y == ry0[ri] + rh[ri] - 1);
            double f = border ? 0.62 : rf[ri];
            nr *= f; ng *= f; nb *= f * 0.97; // slightly warm fresh-concrete tint
          }
        }
        if (nr < 0) nr = 0; if (nr > 255) nr = 255;
        if (ng < 0) ng = 0; if (ng > 255) ng = 255;
        if (nb < 0) nb = 0; if (nb > 255) nb = 255;
        px[i] = (a << 24) | ((int)nr << 16) | ((int)ng << 8) | (int)nb;
      }
    }
  }
  public static string Stats(int[] px, int w, int h) {
    double n = w * h, sr = 0, sg = 0, sb = 0, sr2 = 0, sg2 = 0, sb2 = 0;
    int a0 = 0, white = 0, gray = 0, olive = 0, yellow = 0, blue = 0, dark = 0;
    for (int i = 0; i < px.Length; i++) {
      int argb = px[i];
      int a = (argb >> 24) & 0xFF;
      if (a < 10) { a0++; continue; }
      int r = (argb >> 16) & 0xFF, g = (argb >> 8) & 0xFF, b = argb & 0xFF;
      sr += r; sg += g; sb += b; sr2 += (double)r * r; sg2 += (double)g * g; sb2 += (double)b * b;
      int mx = Math.Max(r, Math.Max(g, b)), mn = Math.Min(r, Math.Min(g, b));
      if (mn > 180) { white++; continue; }
      if (mx - mn < 0.18 * mx) { if (0.299 * r + 0.587 * g + 0.114 * b < 60) dark++; else gray++; continue; }
      if (r > 180 && g > 140 && b < 90) { yellow++; continue; }
      if (b > r + 40 && b > g + 30) { blue++; continue; }
      if (g > r + 8 && g > b + 25) { olive++; continue; }
      if (0.299 * r + 0.587 * g + 0.114 * b < 60) dark++; else gray++;
    }
    double mr = sr / n, mg = sg / n, mb = sb / n;
    double sdr = Math.Sqrt(Math.Max(0, sr2 / n - mr * mr));
    double sdg = Math.Sqrt(Math.Max(0, sg2 / n - mg * mg));
    double sdb = Math.Sqrt(Math.Max(0, sb2 / n - mb * mb));
    return string.Format("mean=({0:F1},{1:F1},{2:F1}) sd=({3:F1},{4:F1},{5:F1}) a<10:{6:F1}% white:{7:F1}% gray:{8:F1}% olive:{9:F1}% yellow:{10:F1}% blue:{11:F1}% dark:{12:F1}%",
      mr, mg, mb, sdr, sdg, sdb, 100.0 * a0 / n, 100.0 * white / n, 100.0 * gray / n, 100.0 * olive / n, 100.0 * yellow / n, 100.0 * blue / n, 100.0 * dark / n);
  }
}
'@
if (-not ('AirfieldKernel' -as [type])) { Add-Type -TypeDefinition $src }

# mode per base name; seed constant per base name so variants keep aligned patches
$map = @{
  'ukr_attarmack'     = 0; 'ukr_attarmack02' = 0
  'ukr_abarfrccmd'    = 1
  'ukr_atcemwall01'   = 2; 'ukr_atcemwall04' = 2; 'ukr_atcemwalltrim01' = 2; 'ukr_atcemblock02' = 2
  'ukr_atarfrctower'  = 3
  'ukr_atrailings01'  = 4
}

$files = Get-ChildItem $texDir -Filter '*.tga' | Where-Object {
  $_.Name -match '^ukr_(abarfrccmd|atarfrctower|atcemblock02|atcemwall01|atcemwall04|atcemwalltrim01|atrailings01|attarmack|attarmack02)(_[a-z]+)?\.tga$'
}

$csv = @('phase;file;w;h;bytes;stats')
$phase = 'before'
foreach ($ph in @('before', 'after')) {
  foreach ($f in $files) {
    if ($ph -eq 'before' -and -not (Test-Path (Join-Path $backupDir $f.Name))) {
      Copy-Item $f.FullName (Join-Path $backupDir $f.Name)
    }
    $r = ReadTga $f.FullName
    $fi = Get-Item $f.FullName
    if ($ph -eq 'after') {
      $base = $f.Name -replace '^(ukr_[a-z0-9]+?)(_[a-z]+)?\.tga$', '$1'
      if (-not $map.ContainsKey($base)) { throw ('no mode for ' + $f.Name) }
      $mode = $map[$base]
      [long]$seed = 7
      foreach ($ch in $base.ToCharArray()) { $seed = (($seed * 31) + [int][char]$ch) -band 0x7FFFFFFF }
      if ($f.Name -like '*_n.tga') { Write-Output ('  SKIP night glow: ' + $f.Name); continue }
      [AirfieldKernel]::Transform($r.Px, $r.W, $r.H, $mode, [int]$seed)
      $sz = WriteTga32 $f.FullName $r.W $r.H $r.Px
      if ($sz -ne $fi.Length) { throw ('size drift on ' + $f.Name + ': ' + $sz + ' vs ' + $fi.Length) }
      $r2 = ReadTga $f.FullName
      if ($r2.W -ne $r.W -or $r2.H -ne $r.H) { throw ('dim drift on ' + $f.Name) }
    }
    $st = [AirfieldKernel]::Stats($r.Px, $r.W, $r.H)
    $line = $ph + ';' + $f.Name + ';' + $r.W + 'x' + $r.H + ';' + $fi.Length + ';' + $st
    $csv += $line
    Write-Output ('  ' + $ph.PadRight(6) + ' ' + $f.Name.PadRight(30) + ' ' + $r.W + 'x' + $r.H + '  ' + $st)
  }
}
$csvPath = Join-Path $workDir 'STATS.csv'
$csv | Out-File -FilePath $csvPath -Encoding ascii
Write-Output ('stats saved: ' + $csvPath)
