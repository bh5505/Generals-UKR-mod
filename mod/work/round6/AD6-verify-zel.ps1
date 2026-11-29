# AD6-verify-zel.ps1 - independent verification of the rebuilt Zelenskyy portraits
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
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j + 3], [int]$b[$j + 2], [int]$b[$j + 1], [int]$b[$j]))
    }
  }
  return $bmp
}
function LoadAny([string]$p) { if ($p -match '\.tga$') { return (ReadTgaTopDown $p) } else { return (New-Object System.Drawing.Bitmap($p)) } }
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
function Fp($bmp, [int]$x0, [int]$y0, [int]$size, [int]$g) {
  $v = [double[]]::new($g*$g)
  for ($gy=0; $gy -lt $g; $gy++) { for ($gx=0; $gx -lt $g; $gx++) {
      $ax=[int][Math]::Floor($x0 + $gx*$size/$g); $bx=[int][Math]::Floor($x0 + ($gx+1)*$size/$g)-1
      $ay=[int][Math]::Floor($y0 + $gy*$size/$g); $by=[int][Math]::Floor($y0 + ($gy+1)*$size/$g)-1
      if ($bx -lt $ax) { $bx = $ax }; if ($by -lt $ay) { $by = $ay }
      $s=0.0;$n=0
      for($y=$ay;$y -le $by;$y++){for($x=$ax;$x -le $bx;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
      $v[$gy*$g+$gx] = $s/$n } }
  $mean = ($v | Measure-Object -Average).Average
  $var = 0.0; foreach ($t in $v) { $var += ($t-$mean)*($t-$mean) }
  $sd = [Math]::Sqrt($var/$v.Count); if ($sd -lt 1e-6) { $sd = 1e-6 }
  for ($i=0;$i -lt $v.Count;$i++) { $v[$i] = ($v[$i]-$mean)/$sd }
  return ,$v
}
function Corr($a,$b){ $s=0.0; for($i=0;$i -lt $a.Count;$i++){$s+=$a[$i]*$b[$i]}; return $s/$a.Count }
function Corners($bmp,[int]$size,[int]$patch){
  $pts=@(@{n='TL';x=0;y=0},@{n='TR';x=($size-$patch);y=0},@{n='BL';x=0;y=($size-$patch)},@{n='BR';x=($size-$patch);y=($size-$patch)})
  $lums=@(); $o=@()
  foreach($p in $pts){
    $s=0.0;$n=0;$rs=0.0;$gs=0.0;$bs=0.0
    for($y=$p.y;$y -lt ($p.y+$patch);$y++){for($x=$p.x;$x -lt ($p.x+$patch);$x++){
      $px=$bmp.GetPixel($x,$y);$s+=(Lum $px);$rs+=$px.R;$gs+=$px.G;$bs+=$px.B;$n++}}
    $lv=$s/$n;$lums+=$lv
    $o += ("   {0} lum={1,6:N2} rgb=({2:N0},{3:N0},{4:N0})" -f $p.n,$lv,($rs/$n),($gs/$n),($bs/$n))
  }
  $mn=($lums|Measure-Object -Minimum).Minimum;$mx=($lums|Measure-Object -Maximum).Maximum
  $o += ("   avg={0:N2} spread={1:N2}" -f (($lums|Measure-Object -Average).Average),($mx-$mn))
  return $o
}

'### 1. headers of the three written files'
foreach ($f in 'ZelenskyPortrait_192.tga','ZelenskyPortrait_48.tga','ZelenskyPortrait.tga') {
  $p = Join-Path $root ('mod\uk\Art\Textures\' + $f)
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $alphaMin = 255; $nonzero = 0
  for ($i = 21; $i -lt $b.Length; $i += 4) { $a = [int]$b[$i]; if ($a -lt $alphaMin) { $alphaMin = $a }; if ($a -ne 0) { $nonzero++ } }
  "  {0,-26} {1,4}x{2,-4} type={3} bpp={4} desc=0x{5:X2} alphaMin={6} alphaNonZero={7}" -f $f,$w,$h,$b[2],$b[16],$b[17],$alphaMin,$nonzero
}

''
'### 2. corner consistency vs the approved set (Hrom / Melnyk)'
foreach ($f in 'ZelenskyPortrait_192.tga','HromPortrait_192.tga','MelnykPortrait_192.tga') {
  $bmp = LoadAny (Join-Path $root ('mod\uk\Art\Textures\' + $f))
  "  --- $f (art region 192x192 at 0,0) ---"
  (Corners $bmp 192 16) | ForEach-Object { $_ }
  $bmp.Dispose()
}
foreach ($f in 'ZelenskyPortrait_48.tga','HromPortrait_48.tga','MelnykPortrait_48.tga') {
  $bmp = LoadAny (Join-Path $root ('mod\uk\Art\Textures\' + $f))
  "  --- $f (art region 48x48 at 0,0) ---"
  (Corners $bmp 48 8) | ForEach-Object { $_ }
  $bmp.Dispose()
}

''
'### 3. PROVENANCE: the new portraits must match the PHOTOGRAPH, not the generated face'
$photo = LoadAny (Join-Path $root 'mod\work\portraits\prev_zel_192.png')
$gen   = LoadAny (Join-Path $root 'mod\work\round6\out\zelenskyy.png')
$new   = LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga')
$fpPhoto = Fp $photo 0 0 192 16
$fpGen   = Fp $gen 0 0 192 16
$fpNew   = Fp $new 0 0 192 16
"  new vs REAL photo : r={0:N3}" -f (Corr $fpNew $fpPhoto)
"  new vs GENERATED  : r={0:N3}" -f (Corr $fpNew $fpGen)
$new48 = LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga')
$fpNew48 = Fp $new48 0 0 48 16
"  new 48 vs new 192 : r={0:N3}  (picker and dossier must agree)" -f (Corr $fpNew48 $fpNew)

''
'### 4. the FACE was not repainted: unsharp/grade must leave facial structure intact'
# compare the face region (skin centroid ~113,64) before vs after, structure-only
$backup = LoadAny (Join-Path $root 'mod\work\portraits\prev_zel_192.png')
$fpFaceBefore = Fp $backup 40 10 110 16
$fpFaceAfter  = Fp $new 40 10 110 16
"  face region structure r={0:N3}  (>=0.90 means crop+grade only, no repaint)" -f (Corr $fpFaceAfter $fpFaceBefore)

''
'### 5. the set is now internally consistent on background'
$h192 = LoadAny (Join-Path $root 'mod\uk\Art\Textures\HromPortrait_192.tga')
$m192 = LoadAny (Join-Path $root 'mod\uk\Art\Textures\MelnykPortrait_192.tga')
$alls = @()
foreach ($pair in @(@('Zel',$new),@('Hrom',$h192),@('Melnyk',$m192))) {
  $bmp = $pair[1]
  $pts = @(@(0,0),@(176,0),@(0,176),@(176,176))
  $s=0.0;$n=0
  foreach($p in $pts){ for($y=$p[1];$y -lt ($p[1]+16);$y++){for($x=$p[0];$x -lt ($p[0]+16);$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}} }
  $alls += ($s/$n)
  "  {0,-8} corner-avg={1:N2}" -f $pair[0], ($s/$n)
}
"  spread across all three = {0:N2} (a set, not an outlier)" -f ((($alls|Measure-Object -Maximum).Maximum)-(($alls|Measure-Object -Minimum).Minimum))
$photo.Dispose(); $gen.Dispose(); $new.Dispose(); $new48.Dispose(); $backup.Dispose(); $h192.Dispose(); $m192.Dispose()
