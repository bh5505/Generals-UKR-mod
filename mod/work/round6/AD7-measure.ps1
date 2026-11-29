# AD7-measure.ps1 - numeric census of the general portrait family.
# Reads TGAs directly (bottom-up 32bpp desc 0x08) into a top-down byte array.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $desc = [int]$b[17]
  $div = [int]($bpp / 8)
  $top = [bool]($desc -band 0x20)
  $off = 18
  if ($b[0] -ne 0) { $off += [int]$b[0] }
  if ($b[1] -ne 0) { $off += ([int]$b[5] -bor ([int]$b[6] -shl 8)) * $div }
  # materialise top-down RGB triples + alpha
  $rgb = New-Object byte[] ($w * $h * 3)
  $alp = New-Object byte[] ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    $srow = $off + $sy * $w * $div
    $drow = $y * $w * 3
    for ($x = 0; $x -lt $w; $x++) {
      $i = $srow + $x * $div
      $rgb[$drow + $x*3]     = $b[$i+2]
      $rgb[$drow + $x*3 + 1] = $b[$i+1]
      $rgb[$drow + $x*3 + 2] = $b[$i]
      $alp[$y * $w + $x]     = if ($div -eq 4) { $b[$i+3] } else { 255 }
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb; A=$alp; Div=$div }
}

function Stat([string]$p, [string]$label) {
  $t = ReadTgaTop $p
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $sumL = 0.0; $sum2 = 0.0; $n = 0; $minL = 255.0; $maxL = 0.0
  for ($y=0; $y -lt $t.H; $y++) {
    for ($x=0; $x -lt $t.W; $x++) {
      $i = ($y * $t.W + $x) * 3
      $r=[int]$t.RGB[$i]; $g=[int]$t.RGB[$i+1]; $bl=[int]$t.RGB[$i+2]
      [void]$set.Add(($r -shl 16) -bor ($g -shl 8) -bor $bl)
      $L = 0.2126*$r + 0.7152*$g + 0.0722*$bl
      $sumL += $L; $sum2 += $L*$L; $n++
      if ($L -lt $minL) { $minL = $L }
      if ($L -gt $maxL) { $maxL = $L }
    }
  }
  $mean = $sumL / $n
  $var = ($sum2 / $n) - ($mean * $mean)
  if ($var -lt 0) { $var = 0 }
  $sd = [Math]::Sqrt($var)
  $cr=0.0;$cg=0.0;$cb=0.0;$cn=0
  foreach ($q in @(@(0,0), @(($t.W-8),0), @(0,($t.H-8)), @(($t.W-8),($t.H-8)))) {
    for ($yy=0;$yy -lt 8;$yy++){ for($xx=0;$xx -lt 8;$xx++){
      $i = ((($q[1]+$yy) * $t.W) + ($q[0]+$xx)) * 3
      $cr += $t.RGB[$i]; $cg += $t.RGB[$i+1]; $cb += $t.RGB[$i+2]; $cn++ } }
  }
  $corner = '{0},{1},{2}' -f [int]($cr/$cn), [int]($cg/$cn), [int]($cb/$cn)
  $md5 = (Get-FileHash $p -Algorithm MD5).Hash
  '{0,-38} {1,3}x{2,-3} cols={3,6} L:{4,5:N1}..{5,5:N1} mean={6,5:N1} sd={7,5:N1} c=({8,-11}) {9}' -f `
    $label, $t.W, $t.H, $set.Count, $minL, $maxL, $mean, $sd, $corner, $md5.Substring(0,8)
  return [pscustomobject]@{ W=$t.W; H=$t.H; Mean=$mean; Sd=$sd; Corner=$corner; Cols=$set.Count }
}

'=== GENERAL PORTRAIT FAMILY CENSUS ==='
$files = @(
  @('mod\uk\Art\Textures\ZelenskyPortrait.tga',   'ZelenskyPortrait.tga (48, unused)'),
  @('mod\uk\Art\Textures\ZelenskyPortrait_48.tga','ZelenskyPortrait_48 LIVE'),
  @('mod\uk\Art\Textures\ZelenskyPortrait_192.tga','ZelenskyPortrait_192 LIVE'),
  @('mod\work\round6\backup-ZelenskyPortrait_48.PRE-PHOTO.tga','  backup 48 PRE-PHOTO'),
  @('mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga','  backup 192 PRE-PHOTO'),
  @('mod\uk\Art\Textures\HromPortrait_48.tga',   'HromPortrait_48 LIVE'),
  @('mod\uk\Art\Textures\HromPortrait_192.tga',  'HromPortrait_192 LIVE'),
  @('mod\uk\Art\Textures\MelnykPortrait_48.tga', 'MelnykPortrait_48 LIVE'),
  @('mod\uk\Art\Textures\MelnykPortrait_192.tga','MelnykPortrait_192 LIVE')
)
foreach ($f in $files) {
  $p = Join-Path $root $f[0]
  if (-not (Test-Path $p)) { 'MISSING ' + $f[1]; continue }
  $null = Stat $p $f[1]
}

''
'=== LIVE ZelenskyPortrait_48.tga - letterbox hunt (64x64 canvas) ==='
$t = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga')
"canvas $($t.W)x$($t.H)  alpha0count=" + (($t.A | Where-Object { $_ -eq 0 }).Count)
$line = ''
for ($x=0;$x -lt $t.W;$x++){ $s=0.0; for($y=0;$y -lt $t.H;$y++){ $i=($y*$t.W+$x)*3; $s += 0.2126*$t.RGB[$i]+0.7152*$t.RGB[$i+1]+0.0722*$t.RGB[$i+2] }; $line += ('{0,4}' -f [int]($s/$t.H)) }
'col mean L: '; $line
$line = ''
for ($y=0;$y -lt $t.H;$y++){ $s=0.0; for($x=0;$x -lt $t.W;$x++){ $i=($y*$t.W+$x)*3; $s += 0.2126*$t.RGB[$i]+0.7152*$t.RGB[$i+1]+0.0722*$t.RGB[$i+2] }; $line += ('{0,4}' -f [int]($s/$t.W)) }
'row mean L: '; $line

''
'=== 48-window content bbox (rows/cols below L=12 counted as band) ==='
foreach ($pair in @(@('ZelenskyPortrait_48','Z'),@('HromPortrait_48','H'),@('MelnykPortrait_48','M'))) {
  $q = ReadTgaTop (Join-Path $root ("mod\uk\Art\Textures\" + $pair[0] + ".tga"))
  $minX=999;$maxX=-1;$minY=999;$maxY=-1
  for ($y=0;$y -lt $q.H;$y++){ for($x=0;$x -lt $q.W;$x++){
    $i=($y*$q.W+$x)*3
    $L = 0.2126*$q.RGB[$i]+0.7152*$q.RGB[$i+1]+0.0722*$q.RGB[$i+2]
    if ($L -ge 12) { if($x -lt $minX){$minX=$x}; if($x -gt $maxX){$maxX=$x}; if($y -lt $minY){$minY=$y}; if($y -gt $maxY){$maxY=$y} } } }
  '  {0,-24} content bbox x{1}..{2} y{3}..{4}  (w={5} h={6})  aspect={7:N3}' -f `
    $pair[1], $minX, $maxX, $minY, $maxY, ($maxX-$minX+1), ($maxY-$minY+1), (($maxX-$minX+1)/[double]($maxY-$minY+1))
}
