# QA-CameraDiff.ps1 - does the camera actually move? Answer from the FRAME, not from a gate.
#
# WHY THIS EXISTS
#   QaCap.ps1 proves "the scene is animating", not "a key reached the game":
#   QaCap.ps1:590  if ($idleDelta -gt 0.35) { $freshness = 'live-idle' }
#   The key probe is only consulted when the idle probe FAILS, so a camera that cannot move
#   passes the freshness gate forever. Measured: keyDelta always trails idleDelta.
#   So freshness cannot answer the camera question, and neither can the radar (it draws no
#   marker on this build). Only the frame can.
#
# WHAT IT MEASURES (all numbers, never an image in anyone's context)
#   pctFull   % of ALL pixels differing (sum |dR|+|dG|+|dB| > 24)
#   pctView   same, inside the 3D viewport only (excludes bottom HUD, excludes HUD clock box)
#   pctCells  % of 16x16 viewport cells whose MEAN LUMINANCE moved by > CELL_LUM_TOL
#   meanAbs   mean |dRGB| over the viewport
#   bands     per 16-row mean luminance of A and of B, to locate the control bar numerically
#
# THE DISCRIMINATOR (this is the whole point)
#   * ANIMATION (units, smoke, dust) changes a FEW cells slightly.        pctCells low
#   * CAMERA (pan / zoom / menu overlay) changes MOST cells substantially. pctCells high
#   A camera pan or zoom moves the terrain itself, so nearly every 16x16 cell's mean changes.
#   A few walking units cannot do that.
#
# SELF-TEST PROVES THE DISCRIMINATOR, NOT JUST THE CODE PATH
#   case 1 identical frames                  -> expect pctView 0, pctCells 0
#   case 2 same frame shifted 24 px          -> expect pctCells very high  (CAMERA-LIKE)
#   case 3 one 32x32 blob repainted          -> expect pctCells very low   (ANIMATION-LIKE)
#   If the tool cannot separate 2 from 3 it is not a camera test and must not be used.
#
# ASCII ONLY (PowerShell 5.1 rule).

param(
  [string[]]$Pair = @(),          # "a.png,b.png" pairs, repeatable
  [string]$ADir = '',             # or: every consecutive pair in this directory
  [string]$Filter = '*.png',
  [int]$ViewBottom = 0,           # y below which the 3D viewport ends; 0 = auto-detect
  [int]$CellLumTol = 6,           # mean-luminance change that counts a cell as moved
  [switch]$SelfTest,
  [switch]$Quiet
)

$ErrorActionPreference = 'Stop'

Add-Type -AssemblyName System.Drawing

Add-Type -ReferencedAssemblies 'System.Drawing' -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public class CamDiff {
  public const int CELL = 16;
  public const int BAND = 16;

  public class St {
    public int W, H, ViewBottom, CellsTotal, CellsChanged, CellsHit, Bands;
    public double PctFull, PctView, PctCells, MeanAbs;
    public double[] LumA, LumB;
  }

  static byte[] Grab(Bitmap b, out int stride) {
    Rectangle r = new Rectangle(0, 0, b.Width, b.Height);
    BitmapData d = b.LockBits(r, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    stride = d.Stride;
    byte[] buf = new byte[stride * b.Height];
    Marshal.Copy(d.Scan0, buf, 0, buf.Length);
    b.UnlockBits(d);
    return buf;
  }

  public static St Compare(string pa, string pb, int viewBottom, int lumTol) {
    using (Bitmap ia = new Bitmap(Image.FromFile(pa)))
    using (Bitmap ib = new Bitmap(Image.FromFile(pb))) {
      if (ia.Width != ib.Width || ia.Height != ib.Height) throw new Exception("SIZE_MISMATCH");
      int W = ia.Width, H = ia.Height;
      if (viewBottom <= 0 || viewBottom > H) viewBottom = H;

      int sa, sb;
      byte[] a = Grab(ia, out sa);
      byte[] b = Grab(ib, out sb);

      St s = new St();
      s.W = W; s.H = H; s.ViewBottom = viewBottom;

      // HUD clock box: top-left, the one region that moves on a frozen frame (protocol 1.4)
      int CW = 150, CH = 26;

      long nFull = 0, dFull = 0, nView = 0, dView = 0;
      long sumAbs = 0, nAbs = 0;

      int cw = W / CELL + 1, ch = viewBottom / CELL + 1;
      if (cw < 1) cw = 1; if (ch < 1) ch = 1;
      long[] cellA = new long[cw * ch], cellB = new long[cw * ch];
      int[] cellN = new int[cw * ch];

      int nb = H / BAND + 1;
      s.Bands = nb;
      double[] bandA = new double[nb], bandB = new double[nb];
      long[] bandN = new long[nb];

      for (int y = 0; y < H; y++) {
        int band = y / BAND;
        for (int x = 0; x < W; x++) {
          int oa = y * sa + x * 4;
          int ob = y * sb + x * 4;
          // BGRA byte order
          int dr = Math.Abs(a[oa + 2] - b[ob + 2]);
          int dg = Math.Abs(a[oa + 1] - b[ob + 1]);
          int db = Math.Abs(a[oa] - b[ob]);
          int df = dr + dg + db;
          bool inClock = (x < CW && y < CH);

          nFull++;
          if (df > 24) dFull++;

          double lumA = 0.299 * a[oa + 2] + 0.587 * a[oa + 1] + 0.114 * a[oa];
          double lumB = 0.299 * b[ob + 2] + 0.587 * b[ob + 1] + 0.114 * b[ob];
          bandA[band] += lumA; bandB[band] += lumB; bandN[band]++;

          if (y < viewBottom && !inClock) {
            nView++;
            if (df > 24) dView++;
            sumAbs += df; nAbs++;
            int cx = x / CELL, cy = y / CELL;
            int ci = cy * cw + cx;
            cellA[ci] += (long)lumA; cellB[ci] += (long)lumB; cellN[ci]++;
          }
        }
      }

      s.PctFull = nFull > 0 ? Math.Round(100.0 * dFull / nFull, 3) : 0;
      s.PctView = nView > 0 ? Math.Round(100.0 * dView / nView, 3) : 0;
      s.MeanAbs = nAbs > 0 ? Math.Round((double)sumAbs / nAbs, 2) : 0;

      int changed = 0, hit = 0, total = 0;
      for (int i = 0; i < cellA.Length; i++) {
        if (cellN[i] <= 0) continue;
        total++;
        double ma = (double)cellA[i] / cellN[i];
        double mb = (double)cellB[i] / cellN[i];
        double d = Math.Abs(ma - mb);
        if (d > lumTol) changed++;
        if (d > 24) hit++;
      }
      s.CellsTotal = total; s.CellsChanged = changed; s.CellsHit = hit;
      s.PctCells = total > 0 ? Math.Round(100.0 * changed / total, 2) : 0;

      s.LumA = new double[nb]; s.LumB = new double[nb];
      for (int i = 0; i < nb; i++) {
        s.LumA[i] = bandN[i] > 0 ? Math.Round(bandA[i] / bandN[i], 1) : 0;
        s.LumB[i] = bandN[i] > 0 ? Math.Round(bandB[i] / bandN[i], 1) : 0;
      }
      return s;
    }
  }
}
'@

function Show-Result([string]$label, $s) {
  Write-Host ''
  Write-Host ("pair    : {0}" -f $label)
  Write-Host ("geom    : {0}x{1}  viewport y<{2}  cells={3}" -f $s.W, $s.H, $s.ViewBottom, $s.CellsTotal)
  Write-Host ("pctFull : {0} %   pctView : {1} %   meanAbs : {2}" -f $s.PctFull, $s.PctView, $s.MeanAbs)
  Write-Host ("pctCells: {0} % of 16x16 cells moved > tol   ({1} cells, {2} strongly)" -f $s.PctCells, $s.CellsChanged, $s.CellsHit)
  $verdict = 'ANIMATION-LIKE (local change, camera did not move)'
  if ($s.PctCells -ge 55) { $verdict = 'CAMERA-LIKE (terrain-wide change)' }
  elseif ($s.PctCells -ge 30) { $verdict = 'AMBIGUOUS' }
  Write-Host ("verdict : {0}" -f $verdict)
}

function Show-Bands($s) {
  Write-Host 'bands   : row-band mean luminance  A -> B'
  $line = ''
  for ($i = 0; $i -lt $s.Bands; $i++) {
    $y = $i * 16
    $line += ("[{0,3}] {1,5} -> {2,5}`n" -f $y, $s.LumA[$i], $s.LumB[$i])
  }
  Write-Host $line
}

# ------------------------------------------------------------------ SELFTEST
if ($SelfTest) {
  Write-Host '=== QA-CameraDiff SELFTEST: prove the discriminator discriminates ==='
  $tmp = Join-Path $env:TEMP ("camdiff-" + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $pBase = Join-Path $tmp 'base.png'
  $pSame = Join-Path $tmp 'same.png'
  $pShift = Join-Path $tmp 'shift.png'
  $pBlob = Join-Path $tmp 'blob.png'

  # a synthetic 800x600 "scene": gradient sky + noisy terrain so it has real structure
  $bmp = New-Object System.Drawing.Bitmap(800, 600)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $br = New-Object System.Drawing.Drawing2D.LinearGradientBrush(
    (New-Object System.Drawing.Rectangle(0, 0, 800, 600)),
    [System.Drawing.Color]::FromArgb(70, 110, 60),
    [System.Drawing.Color]::FromArgb(180, 150, 90), 90.0)
  $g.FillRectangle($br, 0, 0, 800, 600)
  $rnd = New-Object System.Random(12345)
  for ($i = 0; $i -lt 900; $i++) {
    $x = $rnd.Next(0, 790); $y = $rnd.Next(0, 590)
    $c = [System.Drawing.Color]::FromArgb($rnd.Next(30, 220), $rnd.Next(30, 220), $rnd.Next(30, 200))
    $b2 = New-Object System.Drawing.SolidBrush($c)
    $g.FillRectangle($b2, $x, $y, $rnd.Next(4, 40), $rnd.Next(4, 30))
    $b2.Dispose()
  }
  $g.Dispose(); $br.Dispose(); $bmp.Save($pBase, [System.Drawing.Imaging.ImageFormat]::Png)

  # case 1: identical copy
  Copy-Item $pBase $pSame -Force

  # case 2: CAMERA-LIKE - the whole terrain shifted 24 px
  $src = New-Object System.Drawing.Bitmap($pBase)
  $dst = New-Object System.Drawing.Bitmap(800, 600)
  $g2 = [System.Drawing.Graphics]::FromImage($dst)
  $g2.DrawImage($src, (New-Object System.Drawing.Rectangle(0, 0, 800, 600)),
    (New-Object System.Drawing.Rectangle(24, 0, 800, 600)), [System.Drawing.GraphicsUnit]::Pixel)
  $g2.Dispose(); $dst.Save($pShift, [System.Drawing.Imaging.ImageFormat]::Png)
  $src.Dispose(); $dst.Dispose()

  # case 3: ANIMATION-LIKE - one 32x32 unit/smoke blob repainted
  $src3 = New-Object System.Drawing.Bitmap($pBase)
  $g3 = [System.Drawing.Graphics]::FromImage($src3)
  $wb = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 240, 250))
  $g3.FillRectangle($wb, 400, 300, 32, 32)
  $g3.Dispose(); $wb.Dispose()
  $src3.Save($pBlob, [System.Drawing.Imaging.ImageFormat]::Png)
  $src3.Dispose()

  $fails = 0
  $c1 = [CamDiff]::Compare($pBase, $pSame, 460, $CellLumTol)
  $c2 = [CamDiff]::Compare($pBase, $pShift, 460, $CellLumTol)
  $c3 = [CamDiff]::Compare($pBase, $pBlob, 460, $CellLumTol)

  Write-Host ''
  Write-Host ("case1 identical     : pctView={0,7}  pctCells={1,6}" -f $c1.PctView, $c1.PctCells)
  Write-Host ("case2 shifted 24px  : pctView={0,7}  pctCells={1,6}   <- CAMERA-LIKE" -f $c2.PctView, $c2.PctCells)
  Write-Host ("case3 one 32x32 blob: pctView={0,7}  pctCells={1,6}   <- ANIMATION-LIKE" -f $c3.PctView, $c3.PctCells)
  Write-Host ''

  if ($c1.PctView -ne 0 -or $c1.PctCells -ne 0) { Write-Host "SELFTEST FAIL: identical frames reported non-zero (pctView=$($c1.PctView) pctCells=$($c1.PctCells))"; $fails++ }
  else { Write-Host 'SELFTEST PASS: identical frames -> 0.000 % / 0 cells' }

  if ($c2.PctCells -lt 55) { Write-Host "SELFTEST FAIL: a 24px terrain shift must read CAMERA-LIKE, got pctCells=$($c2.PctCells)"; $fails++ }
  else { Write-Host "SELFTEST PASS: a 24px terrain shift reads CAMERA-LIKE (pctCells=$($c2.PctCells))" }

  if ($c3.PctCells -ge 30) { Write-Host "SELFTEST FAIL: a 32x32 blob must read ANIMATION-LIKE, got pctCells=$($c3.PctCells) - the metric cannot separate animation from a camera move"; $fails++ }
  else { Write-Host "SELFTEST PASS: a 32x32 blob reads ANIMATION-LIKE (pctCells=$($c3.PctCells))" }

  if ($c3.PctView -le 0) { Write-Host 'SELFTEST FAIL: a painted blob produced no pixel difference at all'; $fails++ }

  # separation margin: the two classes must be far apart, not adjacent
  $sep = $c2.PctCells - $c3.PctCells
  Write-Host ("separation: {0} points between camera-like and animation-like" -f $sep)
  if ($sep -lt 40) { Write-Host "SELFTEST FAIL: separation $sep points is too small to call a real frame"; $fails++ }
  else { Write-Host "SELFTEST PASS: separation $sep points is decisive" }

  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  Write-Host ''
  if ($fails -gt 0) { Write-Host ("SELFTEST RESULT: FAIL ({0} cases)" -f $fails); exit 1 }
  Write-Host 'SELFTEST RESULT: PASS - the tool separates a camera move from animation'
  exit 0
}

# ------------------------------------------------------------------ real pairs
$pairs = New-Object System.Collections.ArrayList
# PowerShell 5.1 delivers array CLI args comma-joined as ONE string (AGENTS.md trap).
# Normalise: flatten every element on ',', then consume the tokens two at a time.
$flat = New-Object System.Collections.ArrayList
foreach ($p in $Pair) { foreach ($t in ($p -split ',')) { if ($t.Trim()) { [void]$flat.Add($t.Trim()) } } }
if ($flat.Count % 2 -ne 0) { Write-Host "bad -Pair: odd number of paths ($($flat.Count)) - need a.png,b.png"; exit 2 }
for ($i = 0; $i -lt $flat.Count; $i += 2) { [void]$pairs.Add(@($flat[$i], $flat[$i + 1])) }
if ($ADir) {
  $files = @(Get-ChildItem -Path $ADir -Filter $Filter -File | Where-Object { $_.Name -notmatch '\.(probe|probe-key|REJECTED|json)' } | Sort-Object Name)
  for ($i = 1; $i -lt $files.Count; $i++) { [void]$pairs.Add(@($files[$i - 1].FullName, $files[$i].FullName)) }
}
if ($pairs.Count -eq 0) { Write-Host 'nothing to compare: pass -Pair "a,b" or -ADir X'; exit 2 }

foreach ($pr in $pairs) {
  if (-not (Test-Path $pr[0])) { Write-Host ("missing: {0}" -f $pr[0]); continue }
  if (-not (Test-Path $pr[1])) { Write-Host ("missing: {0}" -f $pr[1]); continue }
  $s = [CamDiff]::Compare($pr[0], $pr[1], $ViewBottom, $CellLumTol)
  $label = ("{0}  vs  {1}" -f (Split-Path $pr[0] -Leaf), (Split-Path $pr[1] -Leaf))
  Show-Result $label $s
  if (-not $Quiet) { Show-Bands $s }
}
