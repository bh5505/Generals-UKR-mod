# QA-CameraShift.ps1 - does the camera MOVE? Answer by finding the global image translation.
#
# WHY THIS INSTEAD OF QaCap's freshness gate
#   QaCap.ps1:590  if ($idleDelta -gt 0.35) { $freshness = 'live-idle' }
#   The key probe is only consulted when the IDLE probe fails, so the gate passes on animation
#   alone. Measured on 92 captures today: keyDeltaPct ~= idleDeltaPct + 4..6 points always.
#   It proves "the scene is animating", never "my key reached the game".
#   A per-cell mean-luminance metric also fails on real frames: pairs 20 s apart with NO input
#   still read 41-52 % of cells moved (measured, SC-19..27), because the map is animated.
#
# THE IDEA
#   A camera PAN is a rigid translation of the whole view. So if the camera moved by (dx,dy),
#   frame B is (approximately) frame A shifted by (dx,dy). Search for the shift that makes the
#   two frames agree best:
#       d0   = mean |A(x,y) - B(x,y)|            at zero shift
#       dmin = min over (dx,dy) of mean |A(x,y) - B(x+dx,y+dy)|
#       gain = 1 - dmin/d0
#   * ANIMATION ONLY  -> best shift is (0,0), gain ~ 0.
#   * CAMERA PANNED   -> best shift is (dx,dy) != 0 and gain is large.
#   This is a falsifiable, direction-revealing test: it reports the pan vector in pixels.
#
# SELF-TEST injects BOTH cases and requires the tool to get the sign and magnitude right.
# ASCII ONLY (PowerShell 5.1 rule).

param(
  [string[]]$Pair = @(),
  [int]$ViewBottom = 0,
  [int]$Range = 64,          # max shift searched, px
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

public class CamShift {
  public class R {
    public int W, H, ViewBottom;
    public double D0, Dmin, Gain;
    public int BestDx, BestDy;
    public double D0At1;   // d0 for the neighbouring integer shift, sanity
  }

  static byte[] Gray(Bitmap b, out int stride) {
    Rectangle r = new Rectangle(0, 0, b.Width, b.Height);
    BitmapData d = b.LockBits(r, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    stride = d.Stride;
    byte[] buf = new byte[stride * b.Height];
    Marshal.Copy(d.Scan0, buf, 0, buf.Length);
    b.UnlockBits(d);
    return buf;
  }

  // mean |grayA(x,y) - grayB(x+dx,y+dy)| over the overlapping viewport, subsampled by 2
  static double Mad(byte[] a, int sa, byte[] b, int sb, int W, int vb, int dx, int dy) {
    int x0 = dx < 0 ? -dx : 0;
    int x1 = dx > 0 ? W - dx : W;
    int y0 = dy < 0 ? -dy : 0;
    int y1 = dy > 0 ? vb - dy : vb;
    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
    if (x1 > W) x1 = W; if (y1 > vb) y1 = vb;
    if (x1 - x0 < 32 || y1 - y0 < 32) return -1;
    long sum = 0; long n = 0;
    for (int y = y0; y < y1; y += 2) {
      int ra = y * sa, rb = (y + dy) * sb;
      for (int x = x0; x < x1; x += 2) {
        int oa = ra + x * 4, ob = rb + (x + dx) * 4;
        int ga = (a[oa + 2] * 77 + a[oa + 1] * 151 + a[oa] * 28) >> 8;
        int gb = (b[ob + 2] * 77 + b[ob + 1] * 151 + b[ob] * 28) >> 8;
        int df = ga - gb; if (df < 0) df = -df;
        sum += df; n++;
      }
    }
    if (n == 0) return -1;
    return (double)sum / n;
  }

  public static R Compare(string pa, string pb, int viewBottom, int range) {
    using (Bitmap ia = new Bitmap(Image.FromFile(pa)))
    using (Bitmap ib = new Bitmap(Image.FromFile(pb))) {
      if (ia.Width != ib.Width || ia.Height != ib.Height) throw new Exception("SIZE_MISMATCH");
      int W = ia.Width, H = ia.Height;
      if (viewBottom <= 0 || viewBottom > H) viewBottom = H;
      int sa, sb;
      byte[] a = Gray(ia, out sa);
      byte[] b = Gray(ib, out sb);

      R r = new R(); r.W = W; r.H = H; r.ViewBottom = viewBottom;
      r.D0 = Math.Round(Mad(a, sa, b, sb, W, viewBottom, 0, 0), 3);

      double best = double.MaxValue; int bdx = 0, bdy = 0;
      // coarse sweep
      for (int dy = -range; dy <= range; dy += 4) {
        for (int dx = -range; dx <= range; dx += 4) {
          double m = Mad(a, sa, b, sb, W, viewBottom, dx, dy);
          if (m >= 0 && m < best) { best = m; bdx = dx; bdy = dy; }
        }
      }
      // fine refine +-3 around the coarse winner
      for (int dy = bdy - 3; dy <= bdy + 3; dy++) {
        for (int dx = bdx - 3; dx <= bdx + 3; dx++) {
          if (Math.Abs(dx) > range || Math.Abs(dy) > range) continue;
          double m = Mad(a, sa, b, sb, W, viewBottom, dx, dy);
          if (m >= 0 && m < best) { best = m; r.BestDx = dx; r.BestDy = dy; }
        }
      }
      if (best == double.MaxValue) { best = r.D0; r.BestDx = 0; r.BestDy = 0; }
      r.Dmin = Math.Round(best, 3);
      r.Gain = r.D0 > 0 ? Math.Round(1.0 - best / r.D0, 4) : 0;
      return r;
    }
  }
}
'@

function Show-R($label, $r) {
  Write-Host ''
  Write-Host ("pair    : {0}" -f $label)
  Write-Host ("geom    : {0}x{1}  viewport y<{2}" -f $r.W, $r.H, $r.ViewBottom)
  Write-Host ("d0      : {0}   (mean |A-B| at zero shift)" -f $r.D0)
  Write-Host ("dmin    : {0}   at shift dx={1} dy={2}" -f $r.Dmin, $r.BestDx, $r.BestDy)
  Write-Host ("gain    : {0}   (1 - dmin/d0)" -f $r.Gain)
  $moved = ($r.Gain -ge 0.35 -and (([Math]::Abs($r.BestDx) -ge 4) -or ([Math]::Abs($r.BestDy) -ge 4)))
  if ($moved) {
    Write-Host ("verdict : CAMERA MOVED - frame B is frame A translated by ({0},{1}) px" -f $r.BestDx, $r.BestDy)
  } else {
    Write-Host 'verdict : NO CAMERA MOVEMENT - best alignment is ~zero shift, change is local animation'
  }
}

if ($SelfTest) {
  Write-Host '=== QA-CameraShift SELFTEST: must recover a known translation and reject animation ==='
  $tmp = Join-Path $env:TEMP ("camshift-" + [Guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $pBase = Join-Path $tmp 'base.png'
  $pShiftL = Join-Path $tmp 'shiftL.png'
  $pShiftD = Join-Path $tmp 'shiftD.png'
  $pBlob = Join-Path $tmp 'blob.png'

  # textured synthetic "terrain": a gradient plus many random blobs (needs real structure to lock on)
  $bmp = New-Object System.Drawing.Bitmap(800, 600)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.Clear([System.Drawing.Color]::FromArgb(90, 120, 70))
  $rnd = New-Object System.Random(4242)
  for ($i = 0; $i -lt 2200; $i++) {
    $c = [System.Drawing.Color]::FromArgb($rnd.Next(20, 240), $rnd.Next(20, 240), $rnd.Next(20, 200))
    $b2 = New-Object System.Drawing.SolidBrush($c)
    $g.FillRectangle($b2, $rnd.Next(0, 780), $rnd.Next(0, 580), $rnd.Next(3, 26), $rnd.Next(3, 22))
    $b2.Dispose()
  }
  $g.Dispose(); $bmp.Save($pBase, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()

  function ShiftImg($src, $dst, $dx, $dy) {
    $s = New-Object System.Drawing.Bitmap($src)
    $d = New-Object System.Drawing.Bitmap(800, 600)
    $gg = [System.Drawing.Graphics]::FromImage($d)
    $gg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $gg.DrawImage($s, (New-Object System.Drawing.Rectangle($dx, $dy, 800, 600)),
      (New-Object System.Drawing.Rectangle(0, 0, 800, 600)), [System.Drawing.GraphicsUnit]::Pixel)
    $gg.Dispose(); $d.Save($dst, [System.Drawing.Imaging.ImageFormat]::Png); $d.Dispose(); $s.Dispose()
  }
  # camera pans LEFT by 18 (scene content moves right) and DOWN by 10
  ShiftImg $pBase $pShiftL -18 0
  ShiftImg $pBase $pShiftD 0 -10

  # animation: repaint a 28x28 blob and 6 small 4x4 specks, camera unchanged
  $s3 = New-Object System.Drawing.Bitmap($pBase)
  $g3 = [System.Drawing.Graphics]::FromImage($s3)
  $wb = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(250, 245, 235))
  $g3.FillRectangle($wb, 410, 300, 28, 28)
  for ($i = 0; $i -lt 6; $i++) { $g3.FillRectangle($wb, 120 + $i * 90, 180 + $i * 30, 4, 4) }
  $g3.Dispose(); $wb.Dispose()
  $s3.Save($pBlob, [System.Drawing.Imaging.ImageFormat]::Png); $s3.Dispose()

  $fails = 0
  $r1 = [CamShift]::Compare($pBase, $pBase, 460, $Range)
  $r2 = [CamShift]::Compare($pBase, $pShiftL, 460, $Range)
  $r3 = [CamShift]::Compare($pBase, $pShiftD, 460, $Range)
  $r4 = [CamShift]::Compare($pBase, $pBlob, 460, $Range)

  Write-Host ("case1 identical        : gain={0,7}  shift=({1},{2})" -f $r1.Gain, $r1.BestDx, $r1.BestDy)
  Write-Host ("case2 pan left 18px    : gain={0,7}  shift=({1},{2})   expect (-18,0)" -f $r2.Gain, $r2.BestDx, $r2.BestDy)
  Write-Host ("case3 pan down 10px    : gain={0,7}  shift=({1},{2})   expect (0,-10)" -f $r3.Gain, $r3.BestDx, $r3.BestDy)
  Write-Host ("case4 animation blob   : gain={0,7}  shift=({1},{2})   expect ~(0,0) low gain" -f $r4.Gain, $r4.BestDx, $r4.BestDy)
  Write-Host ''

  if ($r1.Gain -ne 0 -or $r1.BestDx -ne 0 -or $r1.BestDy -ne 0) { Write-Host "FAIL: identical frames must give gain=0 shift=(0,0), got gain=$($r1.Gain) shift=($($r1.BestDx),$($r1.BestDy))"; $fails++ } else { Write-Host 'PASS: identical -> gain 0, shift (0,0)' }
  if ([Math]::Abs($r2.BestDx + 18) -gt 2 -or [Math]::Abs($r2.BestDy) -gt 2 -or $r2.Gain -lt 0.5) { Write-Host "FAIL: 18px left pan must be recovered as (-18,0) with high gain, got ($($r2.BestDx),$($r2.BestDy)) gain=$($r2.Gain)"; $fails++ } else { Write-Host 'PASS: 18px left pan recovered' }
  if ([Math]::Abs($r3.BestDy + 10) -gt 2 -or [Math]::Abs($r3.BestDx) -gt 2 -or $r3.Gain -lt 0.5) { Write-Host "FAIL: 10px down pan must be recovered as (0,-10) with high gain, got ($($r3.BestDx),$($r3.BestDy)) gain=$($r3.Gain)"; $fails++ } else { Write-Host 'PASS: 10px down pan recovered' }
  if ([Math]::Abs($r4.BestDx) -gt 3 -or [Math]::Abs($r4.BestDy) -gt 3 -or $r4.Gain -gt 0.4) { Write-Host "FAIL: a repainted blob must NOT look like a pan, got shift=($($r4.BestDx),$($r4.BestDy)) gain=$($r4.Gain) - the search locked onto animation"; $fails++ } else { Write-Host 'PASS: animation is rejected as a pan' }

  Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  Write-Host ''
  if ($fails -gt 0) { Write-Host ("SELFTEST RESULT: FAIL ({0} cases)" -f $fails); exit 1 }
  Write-Host 'SELFTEST RESULT: PASS - pan recovered with correct direction; animation rejected'
  exit 0
}

$flat = New-Object System.Collections.ArrayList
foreach ($p in $Pair) { foreach ($t in ($p -split ',')) { if ($t.Trim()) { [void]$flat.Add($t.Trim()) } } }
if ($flat.Count % 2 -ne 0) { Write-Host "bad -Pair: odd path count ($($flat.Count))"; exit 2 }
for ($i = 0; $i -lt $flat.Count; $i += 2) {
  if (-not (Test-Path $flat[$i])) { Write-Host ("missing: {0}" -f $flat[$i]); continue }
  if (-not (Test-Path $flat[$i + 1])) { Write-Host ("missing: {0}" -f $flat[$i + 1]); continue }
  $r = [CamShift]::Compare($flat[$i], $flat[$i + 1], $ViewBottom, $Range)
  Show-R ("{0}  vs  {1}" -f (Split-Path $flat[$i] -Leaf), (Split-Path $flat[$i + 1] -Leaf)) $r
}
