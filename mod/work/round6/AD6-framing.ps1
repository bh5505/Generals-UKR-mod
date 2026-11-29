# AD6-framing.ps1 - measure head size + background annulus vs the approved set
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) { $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
  return $bmp
}
function LoadAny([string]$p) { if ($p -match '\.tga$') { return (ReadTgaTopDown $p) } else { return (New-Object System.Drawing.Bitmap($p)) } }
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }

# head/skin bbox for the photo-based portrait
$zel = LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')
$x0=999;$x1=-1;$y0=999;$y1=-1;$n=0
for ($y=0;$y -lt 192;$y++){ for($x=0;$x -lt 192;$x++){
  $c=$zel.GetPixel($x,$y); $R=[int]$c.R;$G=[int]$c.G;$B=[int]$c.B
  $mx=[Math]::Max($R,[Math]::Max($G,$B)); $mn=[Math]::Min($R,[Math]::Min($G,$B))
  $sat = if ($mx -eq 0) { 0.0 } else { ($mx-$mn)/[double]$mx }
  if ($R -gt 95 -and $R -gt $G -and $G -gt $B -and ($R-$B) -gt 18 -and ($R-$B) -lt 110 -and $sat -gt 0.14 -and $sat -lt 0.62 -and $R -gt ($B*1.22)) {
    $n++
    if ($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}
    if ($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
  }
}}
"Zelensky head bbox: x $x0..$x1 (w=$($x1-$x0))  y $y0..$y1 (h=$($y1-$y0))  skin px=$n"
"  head width = {0:N1}% of the 192 frame" -f (100.0*($x1-$x0)/192)
"  head height = {0:N1}% of the 192 frame" -f (100.0*($y1-$y0)/192)
"  head centre y = {0:N1}% (0.5 = vertically centred)" -f (100.0*(($y0+$y1)/2.0)/192)
"  head top y = {0:N1}% (how much headroom above the crown)" -f (100.0*$y0/192)

''
'background annulus luminance (r 0.75..0.98 of a centred ellipse) - the "press photo" tell'
foreach ($pair in @(@('Zel',(Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')),@('Hrom',(Join-Path $root 'mod\uk\Art\Textures\HromPortrait_192.tga')),@('Melnyk',(Join-Path $root 'mod\uk\Art\Textures\MelnykPortrait_192.tga')))) {
  $b = LoadAny $pair[1]
  $s=0.0;$c=0;$mxv=0.0
  for($y=0;$y -lt 192;$y++){for($x=0;$x -lt 192;$x++){
    $dx=($x-96.0)/96.0; $dy=($y-96.0)/96.0
    $r=[Math]::Sqrt($dx*$dx+$dy*$dy)
    if ($r -ge 0.75 -and $r -le 0.98) { $v=(Lum $b.GetPixel($x,$y)); $s+=$v; $c++; if($v -gt $mxv){$mxv=$v} }
  }}
  "  {0,-8} annulus mean={1,6:N2}  max={2,6:N1}" -f $pair[0], ($s/$c), $mxv
  $b.Dispose()
}
$zel.Dispose()
