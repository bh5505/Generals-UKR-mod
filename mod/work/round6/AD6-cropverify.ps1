# AD6-cropverify.ps1 - does MakePortrait's default crop reproduce the approved prev_zel_192.png?
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

$src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'
$ref = Join-Path $root 'mod\work\portraits\prev_zel_192.png'

function Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }
function Grid($bmp, [int]$size, [int]$g) {
  $r = @()
  for ($gy=0; $gy -lt $g; $gy++) {
    for ($gx=0; $gx -lt $g; $gx++) {
      $x0=[int]($gx*$size/$g); $x1=[int](($gx+1)*$size/$g)-1
      $y0=[int]($gy*$size/$g); $y1=[int](($gy+1)*$size/$g)-1
      $s=0.0;$n=0
      for($y=$y0;$y -le $y1;$y++){for($x=$x0;$x -le $x1;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
      $r += ($s/$n)
    }
  }
  return ,$r
}

$img = [System.Drawing.Image]::FromFile($src)
$sw = $img.Width; $sh = $img.Height
"source ${sw}x${sh}"
$refBmp = New-Object System.Drawing.Bitmap($ref)
$refGrid = Grid $refBmp 192 12

foreach ($bias in @(0.00, 0.10, 0.20, 0.25, 0.30, 0.35, 0.40, 0.50)) {
  $side = [Math]::Min($sw, $sh)
  $maxTop = $sh - $side
  $top = [int]($maxTop * $bias)
  if ($top -lt 0) { $top = 0 }
  $left = [int](($sw - $side) / 2)
  $bmp = New-Object System.Drawing.Bitmap(192, 192)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.DrawImage($img, (New-Object System.Drawing.Rectangle(0,0,192,192)), $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $gr = Grid $bmp 192 12
  $s=0.0;$mx=0.0
  for ($i=0;$i -lt $gr.Count;$i++){ $d=[Math]::Abs($gr[$i]-$refGrid[$i]); $s+=$d; if($d -gt $mx){$mx=$d} }
  "bias={0,4:N2} top={1,4} left={2} -> mean={3,6:N2} max={4,6:N1}" -f $bias, $top, $left, ($s/$gr.Count), $mx
  $bmp.Dispose()
}
$refBmp.Dispose(); $img.Dispose()
