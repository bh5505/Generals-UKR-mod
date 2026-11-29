# AD6-bbox.ps1 - where does the art actually sit inside the 256x256 canvas, and is it stretched?
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $i = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]$b[$i + 2], [int]$b[$i + 1], [int]$b[$i]))
    }
  }
  return $bmp
}
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }

foreach ($n in 'ZelenskyPortrait_192','HromPortrait_192','MelnykPortrait_192') {
  $bmp = ReadTgaTopDown (Join-Path $root ("mod\uk\Art\Textures\$n.tga"))
  "===== $n (256x256) ====="
  # column profile: max luminance per column
  $colMax = New-Object 'double[]' 256
  $rowMax = New-Object 'double[]' 256
  for ($y=0;$y -lt 256;$y++){ for($x=0;$x -lt 256;$x++){
    $v = Lum $bmp.GetPixel($x,$y)
    if ($v -gt $colMax[$x]) { $colMax[$x] = $v }
    if ($v -gt $rowMax[$y]) { $rowMax[$y] = $v }
  } }
  # first/last column with any content above 20
  $c0 = -1; $c1 = -1; $r0 = -1; $r1 = -1
  for ($x=0;$x -lt 256;$x++) { if ($colMax[$x] -gt 20) { if ($c0 -lt 0) { $c0 = $x }; $c1 = $x } }
  for ($y=0;$y -lt 256;$y++) { if ($rowMax[$y] -gt 20) { if ($r0 -lt 0) { $r0 = $y }; $r1 = $y } }
  "  content bbox: x $c0..$c1   y $r0..$r1"
  # profile summary every 16 px
  $line = ''
  for ($x=0;$x -lt 256;$x+=16){ $line += ('{0,4:N0}' -f $colMax[$x]) }
  "  colMax/16: $line"
  $line = ''
  for ($y=0;$y -lt 256;$y+=16){ $line += ('{0,4:N0}' -f $rowMax[$y]) }
  "  rowMax/16: $line"
  $bmp.Dispose(); ''
}
