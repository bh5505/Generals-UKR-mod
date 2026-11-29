$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function DumpRow($img, $y, $x0, $x1, $step) {
  $s = @()
  for ($x=$x0; $x -le $x1; $x+=$step) {
    $p = $img.Px[$y*$img.W+$x]
    $s += ("{0}:#{1:X2}{2:X2}{3:X2}" -f $x, (($p -shr 16)-band 0xFF), (($p -shr 8)-band 0xFF), ($p -band 0xFF))
  }
  return ($s -join ' ')
}

$fp = ReadTga (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_ui_factionpage.tga')
Write-Output "=== factionpage: disc + field probe ==="
# find the disc: scan for the big blue/olive mass
foreach ($y in @(150, 200, 292, 350, 420, 500)) {
  Write-Output ("row y=$y : " + (DumpRow $fp $y 120 700 40))
}
Write-Output ""
Write-Output "=== factionpage: vertical probe down the disc centre x=399 ==="
for ($y=150; $y -le 520; $y+=20) {
  $p = $fp.Px[$y*$fp.W+399]
  Write-Output ("y={0,4} #{1:X2}{2:X2}{3:X2}" -f $y, (($p -shr 16)-band 0xFF), (($p -shr 8)-band 0xFF), ($p -band 0xFF))
}
