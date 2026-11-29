# A19-ChromeProbe.ps1 - measure the retail GLA chrome rects numerically (no image reads).
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\DdsOps.ps1')

function ProbeRect($tex, [string]$label, [int]$x0, [int]$y0, [int]$x1, [int]$y1) {
  $lum = 0.0; $n = 0; $r = 0.0; $g = 0.0; $b = 0.0; $op = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $p = $tex.Px[$y * $tex.W + $x]
      $a = ($p -shr 24) -band 0xFF
      if ($a -ge 200) { $op++ }
      $r += ($p -shr 16) -band 0xFF; $g += ($p -shr 8) -band 0xFF; $b += $p -band 0xFF
      $lum += (0.299 * (($p -shr 16) -band 0xFF) + 0.587 * (($p -shr 8) -band 0xFF) + 0.114 * ($p -band 0xFF))
      $n++
    }
  }
  if ($n -eq 0) { return }
  '{0,-22} {1,4}x{2,-4} lum={3,6:N1} rgb=({4,3},{5,3},{6,3}) opaque={7}%' -f $label, ($x1-$x0), ($y1-$y0), ($lum/$n), [int]($r/$n), [int]($g/$n), [int]($b/$n), [int](100*$op/$n)
}

$cb = ReadTga (Join-Path $w 'mod\work\ui\base\sucontrolbar512_001.tga')
Write-Host ('== SUControlBar512_001: ' + $cb.W + 'x' + $cb.H)
ProbeRect $cb 'SULogo'          321 1   460 110
ProbeRect $cb 'SULogo-border'   321 1   460 8
ProbeRect $cb 'GLALevelUP'      1   1   98  431
ProbeRect $cb 'SUExpBar'        462 1   483 108
ProbeRect $cb 'SUGeneral'       164 172 229 201
ProbeRect $cb 'SUGeneralH'      164 74  229 103
ProbeRect $cb 'SUWorkerE'       261 228 295 253
ProbeRect $cb 'SUOptions'       172 231 206 255
ProbeRect $cb 'SUChat'          369 254 403 278
ProbeRect $cb 'SUBeacon'        441 254 475 278
ProbeRect $cb 'SUUAttackH'      485 1   507 25
ProbeRect $cb 'SUMaxMin'        292 172 351 198

$base = ReadTga (Join-Path $w 'mod\work\ui\base\Art\Textures\sucommandbar.tga')
Write-Host ('== SUCommandBar: ' + $base.W + 'x' + $base.H)
ProbeRect $base 'InGameUIGLABase-plate' 0 55 799 255
ProbeRect $base 'plate-topstrip'       0 55 799 75
ProbeRect $base 'plate-mid'            0 150 799 200
ProbeRect $base 'plate-left'           0 55 200 255
ProbeRect $base 'plate-right'          600 55 799 255
ProbeRect $base 'plate-buttonzone'     200 470 560 590

$pwr = ReadTga (Join-Path $w 'mod\work\ui\base\Art\Textures\scpurchasepowers512_002.tga')
if ($pwr) {
  Write-Host ('== SCPurchasePowers512_002: ' + $pwr.W + 'x' + $pwr.H)
  ProbeRect $pwr 'PowerWindow'     1 1   393 431
  ProbeRect $pwr 'PowerWindow-top' 1 1   393 60
  ProbeRect $pwr 'PowerWindow-mid' 1 200 393 260
}
$sm = ReadTga (Join-Path $w 'mod\work\ui\base\scsmshelluserinterface512_001.tga')
Write-Host ('== SCSmShell512_001: ' + $sm.W + 'x' + $sm.H)
ProbeRect $sm 'SUEmptyFrame' 301 233 356 280
