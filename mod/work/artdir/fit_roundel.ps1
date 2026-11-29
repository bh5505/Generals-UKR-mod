# fit_roundel.ps1 - fit the outer gold ring of the factionpage roundel by per-row/column
# gold-span analysis, so the measurement is not contaminated by the page border rules.
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
$out = Join-Path $ROOT 'mod\work\artdir\fit_report.txt'
if (Test-Path $out) { Remove-Item $out -Force }
function W([string]$s) { Add-Content -Path $out -Value $s -Encoding ASCII }

$p = Join-Path $ROOT 'mod\uk\Art\Textures\ukr_ui_factionpage.tga'
$bytes=[IO.File]::ReadAllBytes($p)
$Wp=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $Hp=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
$off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
$R=New-Object 'int[]' ($Wp*$Hp); $G=New-Object 'int[]' ($Wp*$Hp); $B=New-Object 'int[]' ($Wp*$Hp)
for($y=0;$y -lt $Hp;$y++){
  $row=if($top){$y}else{$Hp-1-$y}
  $ro=$off+$row*$Wp*4
  for($x=0;$x -lt $Wp;$x++){ $o=$ro+$x*4; $i=$y*$Wp+$x
    $B[$i]=[int]$bytes[$o]; $G[$i]=[int]$bytes[$o+1]; $R[$i]=[int]$bytes[$o+2] }
}
function IsGold([int]$r,[int]$g,[int]$b){
  if($r -lt 115){ return $false }
  if(($r-$b) -lt 50){ return $false }
  if($g -lt 72){ return $false }
  return (($g - $b) -gt 28)
}

# Search window: exclude the page's own border rules (top 8 px, bottom 8 px, and x>790).
$sx0=60; $sx1=790; $sy0=10; $sy1=590
W "search window x ${sx0}..${sx1}  y ${sy0}..${sy1}"
W ""
W "=== per-row gold span (every 20th row) ==="
$rowInfo = @()
for($y=$sy0;$y -le $sy1;$y++){
  $mn=-1;$mx=-1
  for($x=$sx0;$x -le $sx1;$x++){
    $i=$y*$Wp+$x
    if(IsGold $R[$i] $G[$i] $B[$i]){
      if($mn -lt 0){ $mn=$x }
      $mx=$x
    }
  }
  if($mn -ge 0){ $rowInfo += [PSCustomObject]@{ Y=$y; MIN=$mn; MAX=$mx; SPAN=($mx-$mn+1) } }
}
W ("  rows containing gold: " + $rowInfo.Count)
$maxSpan = ($rowInfo | Sort-Object SPAN -Descending | Select-Object -First 1)
W ("  widest row: y=" + $maxSpan.Y + "  x " + $maxSpan.MIN + ".." + $maxSpan.MAX + "  span " + $maxSpan.SPAN)
$topRow = ($rowInfo | Sort-Object Y | Select-Object -First 1)
$botRow  = ($rowInfo | Sort-Object Y | Select-Object -Last 1)
W ("  topmost gold row: y=" + $topRow.Y + "  x " + $topRow.MIN + ".." + $topRow.MAX)
W ("  bottom gold row:  y=" + $botRow.Y + "  x " + $botRow.MIN + ".." + $botRow.MAX)

# vertical span at the widest column
$cxGuess = [int](($maxSpan.MIN + $maxSpan.MAX)/2)
W ""
W ("=== per-column gold span at x=$cxGuess (every 10th row) ===")
$colTop=-1;$colBot=-1
for($y=$sy0;$y -le $sy1;$y++){
  $i=$y*$Wp+$cxGuess
  if(IsGold $R[$i] $G[$i] $B[$i]){ if($colTop -lt 0){$colTop=$y}; $colBot=$y }
}
W ("  gold along the centre column: y ${colTop}..${colBot}")

$cy = ($topRow.Y + $botRow.Y) / 2.0
$ry = ($botRow.Y - $topRow.Y + 1) / 2.0
$cx = ($maxSpan.MIN + $maxSpan.MAX) / 2.0
$rx = $maxSpan.SPAN / 2.0
W ""
W "=== fitted outer ring ==="
W ("  centre ({0:N2}, {1:N2})   rx {2:N2}   ry {3:N2}   rx/ry {4:N4}" -f $cx,$cy,$rx,$ry,($rx/$ry))

# Now: the inner structure along the vertical centre line, as a band map
W ""
W "=== vertical band map through centre x=$cx (0=black . / 1=gold G / 2=blue B / 3=other) ==="
$prev=-1; $runStart=0
for($y=[int]$cy-320;$y -le [int]$cy+320;$y++){
  if($y -lt 0 -or $y -ge $Hp){ continue }
  $i=$y*$Wp+[int]$cx
  $cls=3
  if(IsGold $R[$i] $G[$i] $B[$i]){ $cls=1 }
  elseif($B[$i] -gt $R[$i]+18 -and $B[$i] -gt 45){ $cls=2 }
  elseif([Math]::Max($R[$i],[Math]::Max($G[$i],$B[$i])) -lt 45){ $cls=0 }
  if($cls -ne $prev){
    if($prev -ge 0){
      $nm = @('black','gold','blue','other')[$prev]
      W ("  y {0,4}..{1,4}  ({2,3} px)  {3}" -f $runStart,($y-1),($y-$runStart),$nm)
    }
    $prev=$cls; $runStart=$y
  }
}
if($prev -ge 0){
  $nm = @('black','gold','blue','other')[$prev]
  $endY = [int]$cy + 320
  if ($endY -ge $Hp) { $endY = $Hp - 1 }
  W ("  y {0,4}..{1,4}  ({2,3} px)  {3}" -f $runStart,$endY,($endY - $runStart + 1),$nm)
}
Write-Output "written to $out"
