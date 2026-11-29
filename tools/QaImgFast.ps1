# QaImgFast.ps1 - fast bitmap helpers (LockBits, not GetPixel). Dot-source or use -Mode.
#
# WHY: GetPixel over a 167x152 region x 19 samples is slow enough that a diagnostic run
# timed out, and one earlier loop walked past the bitmap edge. LockBits over a byte[] is
# ~100x faster and cannot silently mis-address a pixel.
#
# Modes:
#   -Mode Diff   -A a.png -B b.png -Rect x0,y0,x1,y1      -> differing pixel % in the rect
#   -Mode Stats  -A a.png -Rect x0,y0,x1,y1               -> colour stats for the rect
#   -Mode DiffAll -A a.png -B b.png -Rect x0,y0,x1,y1     -> same as Diff (kept for clarity)
#   -SelfTest                                            -> proves Diff catches a change and
#                                                           reports 0 on identical input
param(
  [string]$A, [string]$B,
  [string]$Rect = '0,0,800,600',
  [ValidateSet('Diff','Stats')][string]$Mode = 'Diff',
  [int]$Tolerance = 24,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
if (-not ('QaFastBmp' -as [type])) {
Add-Type -ReferencedAssemblies 'System.Drawing.dll','System.Drawing' -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class QaFastBmp {
    public static Bitmap Load(string path) {
        using (var tmp = new Bitmap(path)) { return new Bitmap(tmp); }
    }
    // returns [w,h,stride,bytes]
    public static object[] Lock(Bitmap b) {
        var r = new Rectangle(0, 0, b.Width, b.Height);
        var d = b.LockBits(r, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        int stride = d.Stride;
        byte[] buf = new byte[stride * b.Height];
        Marshal.Copy(d.Scan0, buf, 0, buf.Length);
        b.UnlockBits(d);
        return new object[] { b.Width, b.Height, stride, buf };
    }
    public static double DiffPct(Bitmap a, Bitmap b, int x0, int y0, int x1, int y1, int tol) {
        var A = Lock(a); var B = Lock(b);
        int wa=(int)A[0], ha=(int)A[1], sa=(int)A[2]; byte[] ba=(byte[])A[3];
        int wb=(int)B[0], hb=(int)B[1], sb=(int)B[2]; byte[] bb=(byte[])B[3];
        if (x0<0) x0=0; if (y0<0) y0=0;
        if (x1>wa) x1=wa; if (y1>hb) y1=hb;
        if (x1>wb) x1=wb;
        int diff=0, n=0;
        for (int y=y0; y<y1; y++) {
            int ra=y*sa, rb=y*sb;
            for (int x=x0; x<x1; x++) {
                int ia=ra+x*4, ib=rb+x*4;
                int d = Math.Abs(ba[ia]-bb[ib]) + Math.Abs(ba[ia+1]-bb[ib+1]) + Math.Abs(ba[ia+2]-bb[ib+2]);
                if (d > tol) diff++;
                n++;
            }
        }
        if (n==0) return -1;
        return 100.0*diff/n;
    }
    // distinct colours and mean luminance in the rect
    public static double[] Stats(Bitmap a, int x0, int y0, int x1, int y1) {
        var A = Lock(a);
        int w=(int)A[0], h=(int)A[1], s=(int)A[2]; byte[] p=(byte[])A[3];
        if (x0<0) x0=0; if (y0<0) y0=0; if (x1>w) x1=w; if (y1>h) y1=h;
        var set = new System.Collections.Generic.HashSet<int>();
        double lum=0; int n=0;
        for (int y=y0; y<y1; y++) {
            int r=y*s;
            for (int x=x0; x<x1; x++) {
                int i=r+x*4;
                int c = (p[i+3]<<24) | (p[i+2]<<16) | (p[i+1]<<8) | p[i];
                set.Add(c);
                lum += 0.114*p[i] + 0.587*p[i+1] + 0.299*p[i+2];
                n++;
            }
        }
        return new double[] { set.Count, n>0 ? lum/n : 0, n };
    }
}
'@
}

if ($SelfTest) {
  $bad = 0
  $t = Join-Path $env:TEMP ('qaFast-' + [guid]::NewGuid().ToString('N').Substring(0,6))
  New-Item -ItemType Directory -Force $t | Out-Null
  try {
    $b1 = New-Object System.Drawing.Bitmap(200,200)
    $g = [System.Drawing.Graphics]::FromImage($b1); $g.Clear([System.Drawing.Color]::FromArgb(10,10,10)); $g.Dispose()
    $p1 = Join-Path $t 'a.png'; $b1.Save($p1); $b1.Dispose()

    $b2 = New-Object System.Drawing.Bitmap(200,200)
    $g = [System.Drawing.Graphics]::FromImage($b2); $g.Clear([System.Drawing.Color]::FromArgb(10,10,10)); $g.Dispose()
    $p2 = Join-Path $t 'b.png'; $b2.Save($p2); $b2.Dispose()

    $ia = [QaFastBmp]::Load($p1); $ib = [QaFastBmp]::Load($p2)
    $d0 = [QaFastBmp]::DiffPct($ia,$ib,0,0,200,200,24)
    if ($d0 -gt 0.001) { $bad++; Write-Host ("SELFTEST FAIL identical frames reported {0}% difference" -f $d0) }
    else { Write-Host ("SELFTEST OK  identical frames -> {0}%" -f $d0) }
    $ia.Dispose(); $ib.Dispose()

    # inject a change covering exactly half the rect
    $b3 = New-Object System.Drawing.Bitmap(200,200)
    $g = [System.Drawing.Graphics]::FromImage($b3); $g.Clear([System.Drawing.Color]::FromArgb(10,10,10)); $g.Dispose()
    $g = [System.Drawing.Graphics]::FromImage($b3); $g.FillRectangle([System.Drawing.Brushes]::White,0,0,100,200); $g.Dispose()
    $p3 = Join-Path $t 'c.png'; $b3.Save($p3); $b3.Dispose()
    $ia = [QaFastBmp]::Load($p1); $ic = [QaFastBmp]::Load($p3)
    $d1 = [QaFastBmp]::DiffPct($ia,$ic,0,0,200,200,24)
    if ([Math]::Abs($d1-50.0) -gt 1.0) { $bad++; Write-Host ("SELFTEST FAIL half-frame change reported {0}% (expect ~50)" -f $d1) }
    else { Write-Host ("SELFTEST OK  half-frame change -> {0}% (expect ~50)" -f [Math]::Round($d1,2)) }
    # rect scoping: a change ONLY outside the rect must score 0 inside it
    $d2 = [QaFastBmp]::DiffPct($ia,$ic,100,0,200,200,24)
    if ($d2 -gt 0.001) { $bad++; Write-Host ("SELFTEST FAIL rect scoping: changed-outside rect scored {0}%" -f $d2) }
    else { Write-Host ("SELFTEST OK  rect scoping: change outside rect -> {0}%" -f $d2) }
    $ia.Dispose(); $ic.Dispose()
  } finally { Remove-Item $t -Recurse -Force -ErrorAction SilentlyContinue }
  if ($bad -eq 0) { Write-Host 'RESULT: SELFTEST PASS'; exit 0 }
  Write-Host ("RESULT: SELFTEST FAIL ({0})" -f $bad); exit 1
}

$v = @($Rect -split ',' | ForEach-Object { [int]$_ })
$ia = [QaFastBmp]::Load((Resolve-Path $A).Path)
if ($Mode -eq 'Diff') {
  if (-not $B) { Write-Host 'Diff needs -B'; exit 2 }
  $ib = [QaFastBmp]::Load((Resolve-Path $B).Path)
  $d = [QaFastBmp]::DiffPct($ia,$ib,$v[0],$v[1],$v[2],$v[3],$Tolerance)
  Write-Host ("DIFF {0} vs {1} rect({2}) = {3}% (tol {4})" -f (Split-Path $A -Leaf),(Split-Path $B -Leaf),($v -join ','),[Math]::Round($d,2),$Tolerance)
  $ib.Dispose()
} else {
  $s = [QaFastBmp]::Stats($ia,$v[0],$v[1],$v[2],$v[3])
  Write-Host ("STATS {0} rect({1}) colours={2} meanLum={3:N1} (n={4})" -f (Split-Path $A -Leaf),($v -join ','),$s[0],$s[1],$s[2])
}
$ia.Dispose()
