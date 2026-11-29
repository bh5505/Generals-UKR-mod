# CCXOrientationTest.ps1 - DECISIVE test of TGA v-orientation.
#
# Builds a synthetic 8-band texture whose bands are unmistakable, retargets a COPY of the CC model to use
# it, then projects it back onto world Z. Whichever band shows up at the TOP of the wall tells us the truth.
#
# Band layout in the image as ReadTga presents it (row 0 = visual top):
#   row 0-15   RED       (#FF0000)   <- "image top"
#   row 16-31  ORANGE
#   row 32-47  YELLOW
#   row 48-63  GREEN
#   row 64-79  CYAN
#   row 80-95  BLUE
#   row 96-111 PURPLE
#   row112-127 WHITE
#
# If v=0 samples the image TOP, then low v (= low world Z on this model) will read RED.
param([string]$Work = 'C:\Users\libby\Default Project\mod\work\ccx')
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"
New-Item -ItemType Directory -Force $Work | Out-Null

# 1) synthetic banded texture
$W2 = 64; $H2 = 128
$cols = @(
  @(255, 0, 0), @(255, 128, 0), @(255, 255, 0), @(0, 200, 0),
  @(0, 255, 255), @(0, 0, 255), @(160, 0, 200), @(255, 255, 255)
)
$px = New-Object 'int[]' ($W2 * $H2)
for ($y = 0; $y -lt $H2; $y++) {
  $band = [int][Math]::Floor($y / 16)
  if ($band -gt 7) { $band = 7 }
  $c = $cols[$band]
  for ($x = 0; $x -lt $W2; $x++) {
    $px[$y * $W2 + $x] = (255 -shl 24) -bor ($c[0] -shl 16) -bor ($c[1] -shl 8) -bor $c[2]
  }
}
$texDir = Join-Path $Work 'textest'
New-Item -ItemType Directory -Force $texDir | Out-Null
WriteTga32 (Join-Path $texDir 'ukr_ccx_orient.tga') $W2 $H2 $px | Out-Null

# 2) copy of the model with ONLY the wall slot retargeted to the band texture
$mapFile = Join-Path $Work 'orient-map.tsv'
[System.IO.File]::WriteAllLines($mapFile, @('UKR_UTWallg.tga' + [char]9 + 'ukr_ccx_orient.tga'), (New-Object System.Text.UTF8Encoding($false)))
& powershell -NoProfile -ExecutionPolicy Bypass -File "$w\tools\W3DRebuild.ps1" `
  -Src "$w\mod\uk\Art\W3D\UkrCmdHQ.w3d" -Dst (Join-Path $Work 'orient.w3d') `
  -MapFile $mapFile | ForEach-Object { "  $_" }

# 3) project
& powershell -NoProfile -ExecutionPolicy Bypass -File "$w\tools\CCXProject.ps1" `
  -Path (Join-Path $Work 'orient.w3d') -TexDir $texDir -MeshName 'C1UBCMDHQ' -Bands 10 2>&1
