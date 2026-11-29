$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}

$img = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$img.W
# ring only (we know the device lives at 46..94 x 35..72)
Write-Output "=== free interior width at each row (inside the wreath, excluding the device) ==="
for ($y=20; $y -le 92; $y+=2) {
  $first=-1; $last=-1
  for ($x=0; $x -lt $IW; $x++) {
    if (IsGold $img.Px[$y*$IW+$x]) { if ($first -lt 0) { $first=$x }; $last=$x }
  }
  # the wreath is a ring: gold at the far left and far right only.
  # find the inner edge by scanning inward from each side for the first non-gold run
  $inL = $first; $inR = $last
  $x = $first
  while ($x -lt $IW -and (IsGold $img.Px[$y*$IW+$x])) { $x++ }
  $inL = $x
  $x = $last
  while ($x -ge 0 -and (IsGold $img.Px[$y*$IW+$x])) { $x-- }
  $inR = $x
  $free = $inR - $inL + 1
  if ($free -gt 0) {
    Write-Output ("y={0,3}  inner span x[{1,3}..{2,3}]  free width {3,3}" -f $y,$inL,$inR,$free)
  } else {
    Write-Output ("y={0,3}  (wreath solid across)" -f $y)
  }
}
