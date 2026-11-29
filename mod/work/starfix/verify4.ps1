$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}

$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\out\ukr_cb_logo.orig.tga')
$IW=$o.W; $IH=$o.H

# ---- ORIGINAL wreath mask = gold, but NOT the star device component ----------------
$mask = New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $mask.Length;$i++){ $mask[$i] = IsGold $o.Px[$i] }
$lab = New-Object 'int[]' ($IW*$IH); $nc=0; $comps=@()
for($s=0;$s -lt $mask.Length;$s++){
  if(-not $mask[$s] -or $lab[$s] -ne 0){continue}
  $nc++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$nc
  $c=0;$x0=$IW;$x1=-1;$y0=$IH;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$c++;$y=[int][math]::Floor($i/$IW);$x=$i-$y*$IW
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $IW-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $mask[$i-$IW] -and $lab[$i-$IW] -eq 0){$lab[$i-$IW]=$nc;$q.Enqueue($i-$IW)}
    if($y -lt $IH-1 -and $mask[$i+$IW] -and $lab[$i+$IW] -eq 0){$lab[$i+$IW]=$nc;$q.Enqueue($i+$IW)}
  }
  $comps += [PSCustomObject]@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1}
}
$ring = $comps | Sort-Object @{Expression={($_.X1-$_.X0)*($_.Y1-$_.Y0)}} -Descending | Select-Object -First 1
$wreath = New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $wreath.Length;$i++){ if($lab[$i] -eq $ring.Id){ $wreath[$i]=$true } }
$wcnt=0; for($i=0;$i -lt $wreath.Length;$i++){ if($wreath[$i]){$wcnt++} }
Write-Output "original wreath: $wcnt px"

# ---- GLYPH mask = pixels that CHANGED and are now gold ----------------------------
# (the inpainted field pixels also changed but are not gold, so this isolates the glyph)
$glyph = New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $glyph.Length;$i++){
  if (($o.Px[$i] -ne $n.Px[$i]) -and (IsGold $n.Px[$i])) { $glyph[$i]=$true }
}
$gcnt=0; for($i=0;$i -lt $glyph.Length;$i++){ if($glyph[$i]){$gcnt++} }
Write-Output "output glyph (changed+gold): $gcnt px"

# ---- OVERLAP: glyph pixels that sit on the original wreath -----------------------
$overlap=0
for($i=0;$i -lt $glyph.Length;$i++){ if($glyph[$i] -and $wreath[$i]){ $overlap++ } }
Write-Output "OVERLAP glyph-on-wreath: $overlap px"
Write-Output ""

# ---- vertical free span through the disc centre x=70 ----------------------------
Write-Output "vertical gold runs at x=70 (original):"
$cur=0;$runs=@()
for($y=0;$y -lt $IH;$y++){ if($wreath[$y*$IW+70]){$cur++}else{ if($cur -gt 0){$runs+="$($y-$cur)-$($y-1)"; $cur=0} } }
if($cur -gt 0){ $runs += "$($IH-$cur)-$($IH-1)" }
Write-Output ("  " + ($runs -join ', '))
Write-Output ""

# ---- glyph bbox + true clearance ------------------------------------------------
$gx0=$IW;$gx1=-1;$gy0=$IH;$gy1=-1
for($y=0;$y -lt $IH;$y++){for($x=0;$x -lt $IW;$x++){ if($glyph[$y*$IW+$x]){ if($x -lt $gx0){$gx0=$x};if($x -gt $gx1){$gx1=$x};if($y -lt $gy0){$gy0=$y};if($y -gt $gy1){$gy1=$y} } }}
Write-Output ("glyph bbox: x[{0}..{1}] y[{2}..{3}]  = {4}x{5}" -f $gx0,$gx1,$gy0,$gy1,($gx1-$gx0+1),($gy1-$gy0+1))
