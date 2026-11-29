$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGold2($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { return $true }
  return $false }
function IsBlue2($p){ $r=($p -shr 16)-band 0xFF;$b=$p-band 0xFF
  if ($b -gt ($r+25) -and $b -gt 55) { return $true }
  return $false }
function Lum2($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (0.299*$r + 0.587*$g + 0.114*$b) }
function Cls2($p){
  if (IsGold2 $p) { return 'G' }
  if (IsBlue2 $p) { return 'B' }
  if ((Lum2 $p) -lt 80) { return 'd' }
  return 'o'
}

$path = Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga'
$img = ReadTga $path
$IW = $img.W
$x1 = 30; $x2 = 110
Write-Output "=== cb_logo vertical profile at x=$x1 and x=$x2 ==="
for ($y = 14; $y -le 96; $y++) {
  $p1 = $img.Px[$y*$IW+$x1]
  $p2 = $img.Px[$y*$IW+$x2]
  Write-Output ("{0,3}  {1} {2}" -f $y, (Cls2 $p1), (Cls2 $p2))
}
