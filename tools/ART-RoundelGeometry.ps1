# ART-RoundelGeometry.ps1 - per-column boundary + surviving-class census of the roundel interior.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [double]$Cx = 70.0, [double]$Cy = 54.5, [double]$Rx = 48.5, [double]$Ry = 39.0,
  [double]$RhoRing = 0.78
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8))
$H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$off = 18 + [int]$b[0]
$top = [bool]([int]$b[17] -band 0x20)
function RGB([int]$x,[int]$y) {
  $row = if ($top) { $y } else { $H - 1 - $y }
  $o = $off + ($row * $W + $x) * 4
  return @([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o],[int]$b[$o+3])
}
function ClassOf([int[]]$c) {
  if ($c[3] -lt 24) { return '.' }
  $r=$c[0];$g=$c[1];$bl=$c[2]
  $mx=[Math]::Max($r,[Math]::Max($g,$bl)); $mn=[Math]::Min($r,[Math]::Min($g,$bl))
  $sat = if ($mx -gt 0) { ($mx-$mn)/[double]$mx } else { 0 }
  if ($sat -lt 0.16) {
    if ($mx -ge 195) { return 'W' }
    if ($mx -le 85)  { return 'K' }
    return 'g'
  }
  if (($bl-$r) -gt 25 -and $bl -gt 55) { return 'B' }
  if (($r-$bl) -gt 55 -and $g -gt 95 -and $r -gt 150) { return 'Y' }
  return 'o'
}
"roundel centre ($Cx,$Cy) rx=$Rx ry=$Ry  ring rho>$RhoRing"
"col | rho=1 outer |  firstB..lastB (blue) | firstY..lastY (gold) | boundary"
$bound=@()
for($x=[int]($Cx-$Rx);$x -le [int]($Cx+$Rx);$x++){
  $fb=-1;$lb=-1;$fy=-1;$ly=-1
  for($y=[int]($Cy-$Ry);$y -le [int]($Cy+$Ry);$y++){
    $rho=[Math]::Sqrt([Math]::Pow(($x-$Cx)/$Rx,2)+[Math]::Pow(($y-$Cy)/$Ry,2))
    if ($rho -gt $RhoRing) { continue }
    $cl = ClassOf (RGB $x $y)
    if ($cl -eq 'B') { if($fb -lt 0){$fb=$y}; $lb=$y }
    if ($cl -eq 'Y') { if($fy -lt 0){$fy=$y}; $ly=$y }
  }
  if ($fb -ge 0 -or $fy -ge 0) { $bound += [PSCustomObject]@{X=$x;B0=$fb;B1=$lb;Y0=$fy;Y1=$ly} }
}
# print every 4th column
$bound | Where-Object { (($_.X - [int]($Cx-$Rx)) % 4) -eq 0 } | ForEach-Object {
  "  x={0,4}  blue {1,4}..{2,-4} gold {3,4}..{4,-4}" -f $_.X,$_.B0,$_.B1,$_.Y0,$_.Y1
}
"`ncensus of interior (rho<=$RhoRing):"
$cnt=@{}
for($y=[int]($Cy-$Ry);$y -le [int]($Cy+$Ry);$y++){ for($x=[int]($Cx-$Rx);$x -le [int]($Cx+$Rx);$x++){
  $rho=[Math]::Sqrt([Math]::Pow(($x-$Cx)/$Rx,2)+[Math]::Pow(($y-$Cy)/$Ry,2))
  if ($rho -gt $RhoRing) { continue }
  $cl = ClassOf (RGB $x $y)
  if($cnt.ContainsKey($cl)){$cnt[$cl]++}else{$cnt[$cl]=1} } }
$t=($cnt.Values|Measure-Object -Sum).Sum
$cnt.GetEnumerator() | Sort-Object Value -Descending | ForEach-Object { "   {0} = {1,5} ({2:P1})" -f $_.Key,$_.Value,($_.Value/[double]$t) }
