# ART-RoundelProbe.ps1 - measure the exact geometry/palette of the shipped star roundel,
# so a replacement can reproduce the ring, field split, stripe and stroke weight exactly.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [int]$X0 = 0, [int]$Y0 = 0, [int]$X1 = 0, [int]$Y1 = 0
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8))
$H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$off = 18 + [int]$b[0]
$top = [bool]([int]$b[17] -band 0x20)
if ($X1 -eq 0) { $X1 = $W - 1 }
if ($Y1 -eq 0) { $Y1 = $H - 1 }

function RGB([int]$x,[int]$y) {
  $row = if ($top) { $y } else { $H - 1 - $y }
  $o = $off + ($row * $W + $x) * 4
  return @([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o],[int]$b[$o+3])
}
function Hex([int[]]$c) { '#{0:X2}{1:X2}{2:X2}' -f $c[0],$c[1],$c[2] }

"FILE $([System.IO.Path]::GetFileName($File))  ${W}x${H}  region ($X0,$Y0)..($X1,$Y1)"

# ---- histogram of exact colours in region
$hist=@{}
for ($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){ $c=RGB $x $y; $k="{0},{1},{2},{3}" -f $c[0],$c[1],$c[2],$c[3]
  if ($hist.ContainsKey($k)) { $hist[$k]++ } else { $hist[$k]=1 } } }
$tot = ($hist.Values | Measure-Object -Sum).Sum
"  top exact colours ($tot px):"
$hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 14 | ForEach-Object {
  $p = $_.Key -split ','
  "    {0,8} {1,7:P2}  #{2:X2}{3:X2}{4:X2} a={5}" -f $_.Value, ($_.Value/[double]$tot), [int]$p[0],[int]$p[1],[int]$p[2],[int]$p[3]
}

# ---- horizontal scan through the vertical centre: find ring edges and the blue/gold split
$mcx = [int][Math]::Floor(($X0+$X1)/2)
"  vertical scan at x=$mcx :"
$prev=''; $runs=@()
for ($y=$Y0;$y -le $Y1;$y++){
  $c = RGB $mcx $y
  $r=$c[0];$g=$c[1];$bl=$c[2]
  $mx=[Math]::Max($r,[Math]::Max($g,$bl)); $mn=[Math]::Min($r,[Math]::Min($g,$bl))
  $sat = if ($mx -gt 0) { ($mx-$mn)/[double]$mx } else { 0 }
  $cls = if ($sat -lt 0.12) { if ($mx -ge 200) {'W'} elseif ($mx -le 75) {'K'} else {'g'} } `
         elseif (($bl-$r) -gt 25 -and $bl -gt 60) {'B'} `
         elseif (($r-$bl) -gt 55 -and $g -gt 90) {'Y'} else {'o'}
  if ($cls -ne $prev) { $runs += [PSCustomObject]@{Class=$cls;Y0=$y;Y1=$y}; $prev=$cls }
  else { $runs[-1].Y1 = $y }
}
$runs | ForEach-Object { "    y {0,4}..{1,4} ({2,3}px) {3}" -f $_.Y0,$_.Y1,($_.Y1-$_.Y0+1),$_.Class }

# ---- horizontal scan through the horizontal centre (ring left/right edges)
$mcy = [int][Math]::Floor(($Y0+$Y1)/2)
"  horizontal scan at y=$mcy :"
$prev=''; $runs2=@()
for ($x=$X0;$x -le $X1;$x++){
  $c = RGB $x $mcy
  $r=$c[0];$g=$c[1];$bl=$c[2]
  $mx=[Math]::Max($r,[Math]::Max($g,$bl)); $mn=[Math]::Min($r,[Math]::Min($g,$bl))
  $sat = if ($mx -gt 0) { ($mx-$mn)/[double]$mx } else { 0 }
  $cls = if ($sat -lt 0.12) { if ($mx -ge 200) {'W'} elseif ($mx -le 75) {'K'} else {'g'} } `
         elseif (($bl-$r) -gt 25 -and $bl -gt 60) {'B'} `
         elseif (($r-$bl) -gt 55 -and $g -gt 90) {'Y'} else {'o'}
  if ($cls -ne $prev) { $runs2 += [PSCustomObject]@{Class=$cls;X0=$x;X1=$x}; $prev=$cls }
  else { $runs2[-1].X1 = $x }
}
$runs2 | ForEach-Object { "    x {0,4}..{1,4} ({2,3}px) {3}" -f $_.X0,$_.X1,($_.X1-$_.X0+1),$_.Class }

# ---- ring stroke thickness: count gold runs on the horizontal centre line
$goldRuns = $runs2 | Where-Object { $_.Class -eq 'Y' }
"  gold runs across the horizontal centre: $($goldRuns.Count)"
$goldRuns | Select-Object -First 8 | ForEach-Object { "    x $($_.X0)..$($_.X1) = $($_.X1-$_.X0+1)px" }

# ---- field colours: sample well away from the device
"  field samples:"
foreach ($pt in @(@($X0+8,$mcy), @($X1-8,$mcy), @($mcx,[int]($Y0+6)), @($mcx,[int]($Y1-6)), @($X0+10,[int]($Y0+10)), @($X1-10,[int]($Y1-10)))) {
  $pp = $pt
  $c = RGB $pp[0] $pp[1]
  "    ({0},{1}) = {2}" -f $pp[0],$pp[1],(Hex $c)
}
