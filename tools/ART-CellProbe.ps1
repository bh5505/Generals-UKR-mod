# ART-CellProbe.ps1 - report palette / gold-stripe / device bbox for a list of rects in a TGA.
# Rects are given in IMAGE (top-down) coordinates.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Cells   # "name:x0,y0,x1,y1;name:..."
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
"FILE $([System.IO.Path]::GetFileName($File))  ${W}x${H}  originTop=$top"
foreach ($spec in ($Cells -split ';')) {
  if (-not $spec.Trim()) { continue }
  $p = $spec -split ':'
  $name = $p[0]; $r = ($p[1] -split ',')
  $x0=[int]$r[0]; $y0=[int]$r[1]; $x1=[int]$r[2]; $y1=[int]$r[3]
  $cw=$x1-$x0+1; $ch=$y1-$y0+1
  "`n== $name  ($x0,$y0)..($x1,$y1)  ${cw}x${ch}"
  $hist=@{}
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){ $c=RGB $x $y
    $k = if ($c[3] -lt 128) { 'TRANSPARENT' } else { "{0:X2}{1:X2}{2:X2}" -f $c[0],$c[1],$c[2] }
    if($hist.ContainsKey($k)){$hist[$k]++}else{$hist[$k]=1} } }
  $tot=($hist.Values|Measure-Object -Sum).Sum
  ($hist.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 8) | ForEach-Object {
    "   {0,6} {1,6:P1}  {2}" -f $_.Value,($_.Value/[double]$tot),$_.Key }
  # gold stripe: a row that is >60% gold across the cell
  $stripeRows=@()
  for($y=$y0;$y -le $y1;$y++){
    $g=0;$o=0
    for($x=$x0;$x -le $x1;$x++){ $c=RGB $x $y
      if($c[3] -lt 128){continue}; $o++
      if(($c[0]-gt 150) -and ($c[1]-gt 110) -and ($c[2]-lt 110) -and (($c[0]-$c[2])-gt 60)){$g++} }
    if($o -gt 0 -and ($g/[double]$o) -gt 0.55){ $stripeRows += ($y - $y0) }
  }
  if($stripeRows.Count -gt 0){ "   GOLD STRIPE rows (rel y): " + ($stripeRows -join ',') } else { "   no gold stripe" }
  # device: brightest blob bbox (white star) or brightest non-field
  $lumMax=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){ $c=RGB $x $y; if($c[3] -lt 128){continue}
    $l=0.299*$c[0]+0.587*$c[1]+0.114*$c[2]; if($l -gt $lumMax){$lumMax=$l} } }
  $thr = $lumMax - 55
  $dx0=$W;$dx1=-1;$dy0=$H;$dy1=-1;$dn=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){ $c=RGB $x $y; if($c[3] -lt 128){continue}
    $l=0.299*$c[0]+0.587*$c[1]+0.114*$c[2]
    if($l -ge $thr){ $dn++; if($x -lt $dx0){$dx0=$x}; if($x -gt $dx1){$dx1=$x}; if($y -lt $dy0){$dy0=$y}; if($y -gt $dy1){$dy1=$y} } } }
  "   brightest(lum={0:N0}) blob: {1} px bbox ({2},{3})..({4},{5}) = {6}x{7}  -> rel ({8},{9}) {10}x{11}" -f `
    $lumMax,$dn,$dx0,$dy0,$dx1,$dy1,($dx1-$dx0+1),($dy1-$dy0+1),($dx0-$x0),($dy0-$y0),($dx1-$dx0+1),($dy1-$dy0+1)
}
