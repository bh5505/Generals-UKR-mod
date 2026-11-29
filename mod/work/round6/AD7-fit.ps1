# AD7-fit.ps1 - what does the APPROVED prev_zel_192.png look like numerically, next to Hrom/Melnyk?
# Establishes the target: crop, annulus, corners, subject centroid, letterbox geometry.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function LoadAny([string]$p) {
  if ($p -match '\.tga$') {
    $b = [System.IO.File]::ReadAllBytes($p)
    $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
    $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
    $bmp = New-Object System.Drawing.Bitmap($w,$h)
    for ($y=0;$y -lt $h;$y++){ $row=$h-1-$y; $off=18+($row*$w*4)
      for($x=0;$x -lt $w;$x++){ $j=$off+($x*4)
        $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }
    return $bmp
  }
  return (New-Object System.Drawing.Bitmap($p))
}
function Lum($c){ return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }

function Annulus($bmp,[int]$size){
  $cx=$size/2.0; $cy=$size/2.0; $s=0.0; $n=0; $mx=0.0; $mn=255.0
  for($y=0;$y -lt $size;$y++){ for($x=0;$x -lt $size;$x++){
    $dx=($x-$cx)/$cx; $dy=($y-$cy)/$cy; $r=[Math]::Sqrt($dx*$dx+$dy*$dy)
    if($r -ge 0.75 -and $r -le 0.98){ $v=Lum $bmp.GetPixel($x,$y); $s+=$v; $n++; if($v -gt $mx){$mx=$v}; if($v -lt $mn){$mn=$v} } } }
  return @{ Mean=($s/$n); Max=$mx; Min=$mn }
}
function Corners($bmp,[int]$size,[int]$patch){
  $pts=@(@(0,0),@(($size-$patch),0),@(0,($size-$patch)),@(($size-$patch),($size-$patch)))
  $out=@()
  foreach($p in $pts){ $s=0.0;$n=0;$r=0.0;$g=0.0;$b2=0.0
    for($y=$p[1];$y -lt ($p[1]+$patch);$y++){ for($x=$p[0];$x -lt ($p[0]+$patch);$x++){
      $c=$bmp.GetPixel($x,$y); $s+=(Lum $c); $r+=$c.R; $g+=$c.G; $b2+=$c.B; $n++ } }
    $out += ('({0:N0},{1:N0},{2:N0}) L={3:N1}' -f ($r/$n),($g/$n),($b2/$n),($s/$n)) }
  return ($out -join '  ')
}
function SubjectBox($bmp,[int]$size,[double]$thresh){
  # "subject" = anything brighter than a local background estimate; threshold absolute for now
  $mnX=$size;$mxX=-1;$mnY=$size;$mxY=-1;$sumX=0.0;$sumY=0.0;$n=0
  for($y=0;$y -lt $size;$y++){ for($x=0;$x -lt $size;$x++){
    if((Lum $bmp.GetPixel($x,$y)) -ge $thresh){ if($x -lt $mnX){$mnX=$x}; if($x -gt $mxX){$mxX=$x}
      if($y -lt $mnY){$mnY=$y}; if($y -gt $mxY){$mxY=$y}; $sumX+=$x; $sumY+=$y; $n++ } } }
  if($n -eq 0){ return 'none' }
  return ('x{0}..{1} y{2}..{3} w={4} h={5} centroid=({6:N1},{7:N1}) fill={8:N1}%' -f $mnX,$mxX,$mnY,$mxY,($mxX-$mnX+1),($mxY-$mnY+1),($sumX/$n),($sumY/$n),(100.0*$n/($size*$size)))
}

'=== THE APPROVED TARGET: prev_zel_192.png (what the ruling said is good) ==='
$p = LoadAny (Join-Path $root 'mod\work\portraits\prev_zel_192.png')
"  size $($p.Width)x$($p.Height)"
"  annulus  : " + (Annulus $p 192).Mean.ToString('N2')
"  corners  : " + (Corners $p 192 16)
"  subject  : " + (SubjectBox $p 192 40)
"  subject  : " + (SubjectBox $p 192 70)
$p.Dispose()

''
'=== the SET it must sit beside ==='
foreach($pair in @(@('HromPortrait_192','Hrom'),@('MelnykPortrait_192','Melnyk'))){
  $f = Join-Path $root ("mod\uk\Art\Textures\" + $pair[0] + ".tga")
  $b = LoadAny $f
  "  --- {0} ---" -f $pair[1]
  "  annulus  : " + (Annulus $b 192).Mean.ToString('N2')
  "  corners  : " + (Corners $b 192 16)
  "  subject  : " + (SubjectBox $b 192 40)
  $b.Dispose()
}

''
'=== the RAW SOURCE PHOTO, square-cropped the way MakePortrait does ==='
$src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'
$img = [System.Drawing.Image]::FromFile($src)
"  source $($img.Width)x$($img.Height)"
foreach($bias in @(0.0,0.05,0.10)){
  $side=[Math]::Min($img.Width,$img.Height)
  $maxTop=$img.Height-$side
  $top=[int]($maxTop*$bias); $left=[int](($img.Width-$side)/2)
  $out=New-Object System.Drawing.Bitmap(192,192)
  $g=[System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($img,(New-Object System.Drawing.Rectangle(0,0,192,192)),$left,$top,$side,$side,[System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  "  bias={0:N2} left={1} top={2} side={3}" -f $bias,$left,$top,$side
  "    annulus  : " + (Annulus $out 192).Mean.ToString('N2')
  "    corners  : " + (Corners $out 192 16)
  "    subject  : " + (SubjectBox $out 192 40)
  "    subject  : " + (SubjectBox $out 192 70)
  $out.Dispose()
}
$img.Dispose()
