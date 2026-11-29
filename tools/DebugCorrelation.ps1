# DebugCorrelation.ps1 - why did VerifyPortraitMatchesCameo report r=-0.091 for a portrait that is
# visibly the same picture as its cameo?
# This computes the correlation four ways (as-is, vertical flip, horizontal flip, both) and prints
# the sampled means. If the flip variants score high and as-is scores ~0, the rect is being read
# with the wrong row order; if all are low, the compared regions are not the regions I think.
param(
  [string]$CameoSheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [string]$PortraitSheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$CamL = 249, [int]$CamT = 1,
  [int]$PorL = 125, [int]$PorT = 401
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$cam = ReadTga $CameoSheet
$por = ReadTga $PortraitSheet
"cameo sheet    : $($cam.W)x$($cam.H)"
"portrait sheet : $($por.W)x$($por.H)"

$w = 60; $h = 48
$c = New-Object 'double[]' ($w*$h)
for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) {
  $q = $cam.Px[($CamT + $y) * $cam.W + ($CamL + $x)]
  $c[$y*$w+$x] = 0.299*(($q -shr 16) -band 0xFF) + 0.587*(($q -shr 8) -band 0xFF) + 0.114*($q -band 0xFF)
} }
$p = New-Object 'double[]' ($w*$h)
for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) {
  $acc = 0.0
  for ($oy = 0; $oy -lt 2; $oy++) { for ($ox = 0; $ox -lt 2; $ox++) {
    $q = $por.Px[($PorT + $y*2 + $oy) * $por.W + ($PorL + $x*2 + $ox)]
    $acc += 0.299*(($q -shr 16) -band 0xFF) + 0.587*(($q -shr 8) -band 0xFF) + 0.114*($q -band 0xFF)
  } }
  $p[$y*$w+$x] = $acc / 4.0
} }

function Corr([double[]]$a, [double[]]$b) {
  $ma = ($a | Measure-Object -Average).Average; $mb = ($b | Measure-Object -Average).Average
  $sa=0.0;$sb=0.0;$sab=0.0
  for ($i=0;$i -lt $a.Length;$i++){ $da=$a[$i]-$ma; $db=$b[$i]-$mb; $sa+=$da*$da; $sb+=$db*$db; $sab+=$da*$db }
  if ($sa -le 0 -or $sb -le 0) { return 0 }
  return $sab / [Math]::Sqrt($sa*$sb)
}
function FlipH([double[]]$a) { $o=New-Object 'double[]' ($w*$h); for($y=0;$y -lt $h;$y++){for($x=0;$x -lt $w;$x++){$o[$y*$w+$x]=$a[$y*$w+($w-1-$x)]}}; return $o }
function FlipV([double[]]$a) { $o=New-Object 'double[]' ($w*$h); for($y=0;$y -lt $h;$y++){for($x=0;$x -lt $w;$x++){$o[$y*$w+$x]=$a[($h-1-$y)*$w+$x]}}; return $o }

"cameo    mean L : $([Math]::Round((($c|Measure-Object -Average).Average),2))"
"portrait mean L: $([Math]::Round((($p|Measure-Object -Average).Average),2))"
"r as-is        : $([Math]::Round((Corr $c $p),3))"
"r flipH        : $([Math]::Round((Corr $c (FlipH $p)),3))"
"r flipV        : $([Math]::Round((Corr $c (FlipV $p)),3))"
"r flipV+flipH  : $([Math]::Round((Corr $c (FlipH (FlipV $p))),3))"
''
# where is the national bar in each? it is the most saturated row-band, so it locates the cell.
function BarRow([double[]]$a) {
  $best = -1; $bestV = -1
  for ($y = 0; $y -lt $h; $y++) {
    $v = 0.0
    for ($x = 0; $x -lt $w; $x++) { $v += $a[$y*$w+$x] }
    $v /= $w
    if ($y -lt 6 -or $y -ge $h-6) { if ($v -gt $bestV) { $bestV = $v; $best = $y } }
  }
  return @{ Row = $best; Val = $bestV }
}
$cb = BarRow $c; $pb = BarRow $p
"cameo    brightest edge row: $($cb.Row) (val $([Math]::Round($cb.Val,1)))"
"portrait brightest edge row: $($pb.Row) (val $([Math]::Round($pb.Val,1)))"
'(if these disagree, the two cells are not comparing like with like)'
