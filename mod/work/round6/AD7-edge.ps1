# AD7-edge.ps1 - local-contrast (edge density) map, to find the subject without skin rules.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function LoadCrop([string]$p, [double]$bias, [int]$size) {
  $img = [System.Drawing.Image]::FromFile($p)
  $side = [Math]::Min($img.Width, $img.Height)
  $top = [int](($img.Height - $side) * $bias)
  $left = [int](($img.Width - $side) / 2)
  $sw = $size; $sh = $size
  $out = New-Object System.Drawing.Bitmap($sw, $sh)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $dst = New-Object System.Drawing.Rectangle(0, 0, $sw, $sh)
  $g.DrawImage($img, $dst, $left, $top, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose(); $img.Dispose()
  return $out
}

$bmp = LoadCrop (Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg') 0.05 192

# luminance grid
$L = New-Object 'double[,]' 192,192
for ($y=0; $y -lt 192; $y++) { for ($x=0; $x -lt 192; $x++) {
  $c = $bmp.GetPixel($x,$y); $L[$x,$y] = 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B } }

# edge density = mean |gradient| per 8x8 block
'=== EDGE DENSITY (1 char = 8x8 px). Higher = more detail (face, hair, hands) ==='
$ed = New-Object 'double[,]' 24,24
for ($by=0; $by -lt 24; $by++) { for ($bx=0; $bx -lt 24; $bx++) {
  $s=0.0; $n=0
  for ($y=$by*8; $y -lt ($by*8+8); $y++) { for ($x=$bx*8; $x -lt ($bx*8+8); $x++) {
    if ($x -lt 191 -and $y -lt 191) {
      $gx = [Math]::Abs($L[($x+1),$y] - $L[$x,$y])
      $gy = [Math]::Abs($L[$x,($y+1)] - $L[$x,$y])
      $s += [Math]::Sqrt($gx*$gx + $gy*$gy); $n++ } } }
  $ed[$by,$bx] = $s/$n } }

$ramp = ' .:-=+*#%@'
for ($by=0; $by -lt 24; $by++) {
  $line = ''
  for ($bx=0; $bx -lt 24; $bx++) {
    $v = $ed[$by,$bx]
    $idx = [int][Math]::Floor([Math]::Min(1.0, $v/22.0) * ($ramp.Length-1))
    if ($idx -lt 0) { $idx = 0 }
    $line += $ramp[$idx] }
  '{0,3} |{1}|' -f ($by*8), $line
}
''
'=== brightest blocks (face is normally the brightest coherent region) ==='
$bri = @()
for ($by=0; $by -lt 24; $by++) { for ($bx=0; $bx -lt 24; $bx++) {
  $s=0.0; for ($y=$by*8; $y -lt ($by*8+8); $y++) { for ($x=$bx*8; $x -lt ($bx*8+8); $x++) { $s += $L[$x,$y] } }
  $bri += [pscustomobject]@{ BX=$bx; BY=$by; X=($bx*8); Y=($by*8); L=($s/64.0) } } }
$bri | Sort-Object L -Descending | Select-Object -First 8 | ForEach-Object {
  '  block ({0,3},{1,3})  meanL={2,6:N1}' -f $_.X, $_.Y, $_.L }
''
'=== 3x3 region means (thirds of the frame) ==='
for ($ty=0; $ty -lt 3; $ty++) {
  $row = ''
  for ($tx=0; $tx -lt 3; $tx++) {
    $s=0.0; $n=0
    for ($y=$ty*64; $y -lt ($ty*64+64); $y++) { for ($x=$tx*64; $x -lt ($tx*64+64); $x++) { $s += $L[$x,$y]; $n++ } }
    $row += ('{0,7:N1}' -f ($s/$n)) }
  '  row{0}: {1}' -f $ty, $row }
$bmp.Dispose()

