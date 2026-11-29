# UiIconClassStats.ps1 - measure the base-game cameos that are ICONS (not vehicle photos).
#
# Why: matching "mean saturation of all 47 base cameos" is the wrong target. That mean is
# inflated by saturated blue sky and orange sand inside photographs of vehicles. A science
# icon legitimately contains no sky. The fair comparison class is the base game's own
# icon-type cameos: they are also a graphic object on a stylised field.
#
# Prints per-image and class summary for: L (mean luma), S (mean HSV sat), SD (contrast).
param(
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

# Objects, not a nested array literal: a '@(@(...),@(...))' block whose rows are separated by
# newlines only flattens into one long array (a trap already paid for in this project).
$items = New-Object System.Collections.Generic.List[object]
function AddItem([string]$nm, [string]$tex, [int]$l, [int]$t, [int]$r, [int]$b) {
  $items.Add([pscustomobject]@{ Name = $nm; Tex = $tex; L = $l; T = $t; R = $r; B = $b })
}
AddItem 'SSRepair'       'SSUserInterface512_002.tga'   1   1  61  49
AddItem 'SSRadarVanScan' 'SUUserInterface512_004.tga' 311 101 371 149
AddItem 'SSScudStorm'    'SUUserInterface512_004.tga'   1  51  61  99
AddItem 'SSGLAAmbush'    'SUUserInterface512_004.tga' 249 151 309 199
AddItem 'SSAnthraxBomb'  'SUUserInterface512_004.tga' 125 451 185 499
AddItem 'SSSpySat'       'SAUserInterface512_004.tga'  63 395 123 443
AddItem 'SUGPS01'        'SUUserInterface512_004.tga' 373 251 433 299
AddItem 'SUSneakAttack'  'SUUserInterface512_004.tga' 125 351 185 399
AddItem 'SAScout'        'SAUserInterface512_005.tga' 187   1 247  49
AddItem 'SAArtillery'    'SAUserInterface512_005.tga' 249   1 309  49
AddItem 'SAPatriot'      'SAUserInterface512_005.tga' 435  51 495  99
AddItem 'SASpGunship'    'SAUserInterface512_005.tga' 125 301 185 349
AddItem 'SNMig'          'SNUserInterface512_003.tga' 435 347 495 395
AddItem 'SSMigArmor'     'SSUserInterface512_002.tga'   1  51  61  99

$cache = @{}
$rows = @()
foreach ($it in $items) {
  if (-not $cache.ContainsKey($it.Tex)) {
    $p = Join-Path $TexDir $it.Tex
    if (Test-Path $p) { $cache[$it.Tex] = ReadTga $p } else { $cache[$it.Tex] = $null }
  }
  $img = $cache[$it.Tex]
  if ($null -eq $img) { "MISSING texture $($it.Tex) for $($it.Name)"; continue }
  $cnt = 0; $sl = 0.0; $ss = 0.0
  $vals = New-Object System.Collections.Generic.List[double]
  for ($yy = $it.T; $yy -lt $it.B; $yy++) {
    for ($xx = $it.L; $xx -lt $it.R; $xx++) {
      $cc = $img.Px[$yy * $img.W + $xx]
      if ((UA $cc) -lt 8) { continue }
      $rr = [double](UR $cc); $gg = [double](UG $cc); $bb = [double](UB $cc)
      $lum = 0.299 * $rr + 0.587 * $gg + 0.114 * $bb
      $mx = [Math]::Max($rr, [Math]::Max($gg, $bb)); $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
      $sat = 0.0
      if ($mx -gt 0) { $sat = ($mx - $mn) / $mx }
      $sl += $lum; $ss += $sat; $vals.Add($lum); $cnt++
    }
  }
  if ($cnt -eq 0) { "$($it.Name): no opaque pixels"; continue }
  $mean = $sl / $cnt
  $var = 0.0
  foreach ($v in $vals) { $var += ($v - $mean) * ($v - $mean) }
  $rows += [pscustomobject]@{
    Name = $it.Name; L = [Math]::Round($mean, 1); S = [Math]::Round($ss / $cnt, 3)
    SD = [Math]::Round([Math]::Sqrt($var / $cnt), 1)
  }
}
$rows | Format-Table -AutoSize | Out-String -Width 120
$L = $rows | ForEach-Object { $_.L }
$S = $rows | ForEach-Object { $_.S }
$D = $rows | ForEach-Object { $_.SD }
"icon-class L  mean=$([Math]::Round(($L | Measure-Object -Average).Average,1))  min=$([Math]::Round(($L | Measure-Object -Minimum).Minimum,1))  max=$([Math]::Round(($L | Measure-Object -Maximum).Maximum,1))"
"icon-class S  mean=$([Math]::Round(($S | Measure-Object -Average).Average,3))  min=$([Math]::Round(($S | Measure-Object -Minimum).Minimum,3))  max=$([Math]::Round(($S | Measure-Object -Maximum).Maximum,3))"
"icon-class SD mean=$([Math]::Round(($D | Measure-Object -Average).Average,1))  min=$([Math]::Round(($D | Measure-Object -Minimum).Minimum,1))  max=$([Math]::Round(($D | Measure-Object -Maximum).Maximum,1))"
