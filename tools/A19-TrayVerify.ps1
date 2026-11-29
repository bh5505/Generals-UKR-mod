# A19-TrayVerify.ps1 - numeric probe of the authored tray TGAs.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\DdsOps.ps1')
function VRect($tex, [string]$label, [int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $lum = 0.0; $n = 0; $rr = 0L; $gg = 0L; $bb = 0L; $op = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $p = $tex.Px[$y * $tex.W + $x]
      $a = ($p -shr 24) -band 0xFF
      if ($a -ge 200) { $op++ }
      $rr += ($p -shr 16) -band 0xFF; $gg += ($p -shr 8) -band 0xFF; $bb += $p -band 0xFF
      $lum += (0.299 * (($p -shr 16) -band 0xFF) + 0.587 * (($p -shr 8) -band 0xFF) + 0.114 * ($p -band 0xFF))
      $n++
    }
  }
  '{0,-22} {1,4}x{2,-4} lum={3,6:N1} rgb=({4,3},{5,3},{6,3}) opaque={7}%' -f $label, ($x1-$x0), ($y1-$y0), ($lum/$n), [int]($rr/$n), [int]($gg/$n), [int]($bb/$n), [int](100*$op/$n)
}
$tray = ReadTga (Join-Path $proj 'mod\uk\Art\Textures\ukr_cb_tray.tga')
Write-Host ('== ukr_cb_tray: ' + $tray.W + 'x' + $tray.H)
VRect $tray 'tray(1,1-61,215)'   1 1 61 215
VRect $tray 'blue band'          1 2 61 7
VRect $tray 'yellow hairline'    1 7 61 9
VRect $tray 'cap zone'           1 9 61 31
VRect $tray 'seam gap example'   1 31 61 34
VRect $tray 'transparent right'  62 1 127 255
VRect $tray 'transparent bottom' 1 216 127 255
$cell = ReadTga (Join-Path $proj 'mod\uk\Art\Textures\ukr_cb_traysmall.tga')
Write-Host ('== ukr_cb_traysmall: ' + $cell.W + 'x' + $cell.H)
VRect $cell 'cell(1,1-61,57)'    1 1 61 57
VRect $cell 'border top'         1 1 61 2
VRect $cell 'interior'           8 8 54 50
VRect $cell 'transparent rest'   62 1 127 63
