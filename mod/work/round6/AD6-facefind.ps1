# AD6-facefind.ps1 - locate face (skin tone) and flag (saturated blue/yellow) in the source crop
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

$src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'
$img = [System.Drawing.Image]::FromFile($src)
$sw = $img.Width; $sh = $img.Height
$side = [Math]::Min($sw, $sh)
$left = [int](($sw - $side) / 2)
$top = 0   # approved framing (CropBias 0), verified against prev_zel_192.png

$bmp = New-Object System.Drawing.Bitmap(192, 192)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.DrawImage($img, (New-Object System.Drawing.Rectangle(0,0,192,192)), $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose()

"crop: left=$left top=$top side=$side of ${sw}x${sh} -> 192x192"

$skinPts = New-Object 'System.Collections.Generic.List[int]'
$bluePts = New-Object 'System.Collections.Generic.List[int]'
$yellowPts = New-Object 'System.Collections.Generic.List[int]'
$sx=0.0; $sy=0.0; $sn=0

# coarse masks in 32x32 blocks -> occupancy map
$occ = New-Object 'int[,]' 32,32

for ($y=0; $y -lt 192; $y++) {
  for ($x=0; $x -lt 192; $x++) {
    $c = $bmp.GetPixel($x,$y)
    $R=[int]$c.R; $G=[int]$c.G; $B=[int]$c.B
    $mx=[Math]::Max($R,[Math]::Max($G,$B)); $mn=[Math]::Min($R,[Math]::Min($G,$B))
    $sat = if ($mx -eq 0) { 0.0 } else { ($mx-$mn)/[double]$mx }
    # skin: warm, moderate saturation, R highest
    if ($R -gt 95 -and $R -gt $G -and $G -gt $B -and ($R-$B) -gt 18 -and ($R-$B) -lt 110 -and $sat -gt 0.14 -and $sat -lt 0.62 -and $R -gt ($B*1.22)) {
      $sx += $x; $sy += $y; $sn++
      $bx = [int][Math]::Floor($x / 6.0); if ($bx -gt 31) { $bx = 31 }
      $by = [int][Math]::Floor($y / 6.0); if ($by -gt 31) { $by = 31 }
      $occ[$bx, $by]++
    }
    # flag blue: B clearly highest, decent sat, not dark
    if ($B -gt 70 -and ($B-$R) -gt 22 -and ($B-$G) -gt 6 -and $sat -gt 0.25) { $bluePts.Add(1) }
    # flag yellow
    if ($R -gt 120 -and $G -gt 95 -and ($R-$B) -gt 60 -and ($G-$B) -gt 45) { $yellowPts.Add(1) }
  }
}
"skin pixels: $sn  centroid=({0:N1},{1:N1})" -f ($sx/[Math]::Max(1,$sn)), ($sy/[Math]::Max(1,$sn))
"flag-blue pixels: $($bluePts.Count) ({0:N1}%)" -f (100.0*$bluePts.Count/36864)
"flag-yellow pixels: $($yellowPts.Count) ({0:N1}%)" -f (100.0*$yellowPts.Count/36864)

""
"--- skin occupancy, 32x32 blocks of 6px (a digit = share of 36 px) ---"
for ($by=0; $by -lt 32; $by++) {
  $line=''
  for ($bx=0; $bx -lt 32; $bx++) {
    $v = $occ[$bx,$by]
    if ($v -eq 0) { $line += ' .' } else { $line += ('{0,2}' -f [Math]::Min(9,[int][Math]::Round($v/4))) }
  }
  '{0,2} |{1}|' -f $by, $line
}

""
"--- corner/edge luminance of the CROPPED (ungraded) image ---"
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
$pts = @(@{n='TL';x=0;y=0},@{n='TR';x=176;y=0},@{n='BL';x=0;y=176},@{n='BR';x=176;y=176})
$lums=@()
foreach ($p in $pts) {
  $s=0.0;$n=0;$rs=0.0;$gs=0.0;$bs=0.0
  for($y=$p.y;$y -lt ($p.y+16);$y++){for($x=$p.x;$x -lt ($p.x+16);$x++){$px=$bmp.GetPixel($x,$y);$s+=(Lum $px);$rs+=$px.R;$gs+=$px.G;$bs+=$px.B;$n++}}
  $L=$s/$n; $lums+=$L
  "  {0} lum={1,6:N2} rgb=({2:N0},{3:N0},{4:N0})" -f $p.n,$L,($rs/$n),($gs/$n),($bs/$n)
}
"  avg={0:N2} spread={1:N2}" -f (($lums|Measure-Object -Average).Average), ((($lums|Measure-Object -Maximum).Maximum)-(($lums|Measure-Object -Minimum).Minimum))
$bmp.Dispose(); $img.Dispose()
