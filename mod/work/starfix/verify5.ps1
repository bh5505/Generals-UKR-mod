$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$nimg = ReadTga (Join-Path $ROOT 'mod\work\starfix\out\ukr_cb_logo.orig.tga')
$IW=$o.W;$IH=$o.H;$N=$IW*$IH

$gOld=New-Object 'bool[]' $N; $gNew=New-Object 'bool[]' $N
for($i=0;$i -lt $N;$i++){ $gOld[$i]=IsGold $o.Px[$i]; $gNew[$i]=IsGold $nimg.Px[$i] }

# ---- TRUE new glyph = gold in output that was NOT gold in the original ----
$newGold=0; $nx0=$IW;$nx1=-1;$ny0=$IH;$ny1=-1
for($y=0;$y -lt $IH;$y++){for($x=0;$x -lt $IW;$x++){ $i=$y*$IW+$x
  if($gNew[$i] -and -not $gOld[$i]){ $newGold++
    if($x -lt $nx0){$nx0=$x};if($x -gt $nx1){$nx1=$x};if($y -lt $ny0){$ny0=$y};if($y -gt $ny1){$ny1=$y} } }}
Write-Output ("NEW gold (glyph) px: {0}   bbox x[{1}..{2}] y[{3}..{4}] = {5}x{6}" -f $newGold,$nx0,$nx1,$ny0,$ny1,($nx1-$nx0+1),($ny1-$ny0+1))

# ---- wreath integrity: original gold that is NO LONGER gold ----
$lost=0
for($i=0;$i -lt $N;$i++){ if($gOld[$i] -and -not $gNew[$i]){ $lost++ } }
Write-Output ("gold LOST from the original: {0} px" -f $lost)

# ---- total gold before/after (the visual weight of the mark) ----
$totOld=0;$totNew=0
for($i=0;$i -lt $N;$i++){ if($gOld[$i]){$totOld++}; if($gNew[$i]){$totNew++} }
Write-Output ("total gold px: before {0}  after {1}  delta {2}" -f $totOld,$totNew,($totNew-$totOld))

# ---- ASCII of the NEW glyph only ----
Write-Output ""
Write-Output "=== NEW glyph pixels only (what the player perceives as the replaced device) ==="
for($y=$ny0-1;$y -le $ny1+1;$y++){
  $sb=New-Object System.Text.StringBuilder
  for($x=$nx0-4;$x -le $nx1+4;$x++){
    if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){ [void]$sb.Append(' '); continue }
    $i=$y*$IW+$x
    if($gNew[$i] -and -not $gOld[$i]){ [void]$sb.Append('#') }
    elseif($gOld[$i] -and $gNew[$i]){ [void]$sb.Append('o') }   # existing gold (wreath)
    elseif($gOld[$i] -and -not $gNew[$i]){ [void]$sb.Append('X') } # gold lost
    else { [void]$sb.Append('.') }
  }
  Write-Output ([string]::Format("{0,4}|{1}",$y,$sb.ToString()))
}

