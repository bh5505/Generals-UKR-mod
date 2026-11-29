# CheckTgaRowOrder.ps1 - do WriteTga32 and ReadTga agree about which row is "top"?
#
# WHY THIS GATE EXISTS (2026-11-27):
#   The portrait sheet shipped with the national blue/yellow rule at row 5 of each cell instead of
#   row 92 - a four-row sliver at the TOP and 90 dark rows below. Every cell was therefore packed
#   at the wrong vertical offset, which is what made a portrait that IS the same picture as its
#   cameo correlate at r = -0.09 instead of ~0.95.
#
#   A TGA header descriptor of 0x08 means the file stores rows BOTTOM-UP. If one helper assumes
#   bottom-up and the other assumes top-down, the round trip is silently mirrored: no error, valid
#   file, backwards picture. That is worth a permanent one-second check rather than a paragraph of
#   explanation.
#
# METHOD: write a tiny image with a known top row and bottom row, read it back, and assert the
# colour of row 0 is the colour that was written to row 0.
param(
  [string]$Tmp = (Join-Path $env:TEMP 'tgacheck.tga')
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$img = UImg 4 2 0
for ($x = 0; $x -lt 4; $x++) {
  $img.Px[0 * 4 + $x] = (UArgb 255 255 0 0)      # row 0 = top = RED
  $img.Px[1 * 4 + $x] = (UArgb 255 0 0 255)      # row 1 = bottom = BLUE
}
$null = WriteTga32 $Tmp 4 2 $img.Px
$back = ReadTga $Tmp
$top = $back.Px[0]
$bot = $back.Px[4]
$desc = [System.IO.File]::ReadAllBytes($Tmp)[17]

'=== CheckTgaRowOrder ==='
"header descriptor : 0x{0:X2}  (0x08 = rows stored bottom-up)" -f $desc
"wrote row0=RED row1=BLUE"
"read  row0=R{0} G{1} B{2}" -f (($top -shr 16) -band 0xFF), (($top -shr 8) -band 0xFF), ($top -band 0xFF)
"read  row1=R{0} G{1} B{2}" -f (($bot -shr 16) -band 0xFF), (($bot -shr 8) -band 0xFF), ($bot -band 0xFF)

$ok = ((($top -shr 16) -band 0xFF) -gt 200) -and (($top -band 0xFF) -lt 60)
if ($ok) { 'RESULT: PASS - WriteTga32 and ReadTga agree on row order'; exit 0 }
'RESULT: FAIL - the read is vertically mirrored relative to the write'
'         every rect computed from a written sheet will be off by (height-1-2y).'
exit 1
