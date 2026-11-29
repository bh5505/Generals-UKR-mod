$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}

$origPath = Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga'
$outPath  = Join-Path $ROOT 'mod\work\starfix\out\ukr_cb_logo.orig.tga'
$o = ReadTga $origPath
$n = ReadTga $outPath
$IW=$o.W

# device bbox in the ORIGINAL
$DX0=46;$DX1=94;$DY0=35;$DY1=72

# 1) COLLISION: glyph pixels in output that land on ORIGINAL gold outside the device box
$collide = 0
for ($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $po = $o.Px[$y*$IW+$x]; $pn = $n.Px[$y*$IW+$x]
  if (-not (IsGold $pn)) { continue }              # not gold in output
  $inBox = ($x -ge ($DX0-4) -and $x -le ($DX1+4) -and $y -ge ($DY0-6) -and $y -le ($DY1+6))
  if ($inBox) { continue }                          # glyph lives here by design
  if (IsGold $po) { $collide++ }                    # was already gold (wreath) - but we skip box
}}
Write-Output "A) glyph-vs-wreath collision outside the device box: $collide px"

# 2) Did any pixel OUTSIDE (device box + 3px) change at all?
$changedOutside = 0
for ($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $po=$o.Px[$y*$IW+$x]; $pn=$n.Px[$y*$IW+$x]
  if ($po -ne $pn) {
    $inBox = ($x -ge ($DX0-6) -and $x -le ($DX1+6) -and $y -ge ($DY0-8) -and $y -le ($DY1+8))
    if (-not $inBox) { $changedOutside++ }
  }
}}
Write-Output "B) pixels changed OUTSIDE the device box+margin: $changedOutside  (must be 0)"

# 3) stroke width of the tryzub stem: horizontal runs of gold per row in the output
Write-Output "C) gold run widths per row (output), device box only:"
for ($y=30; $y -le 86; $y+=2) {
  $runs=@(); $cur=0
  for ($x=$DX0-10; $x -le $DX1+10; $x++) {
    if (IsGold $n.Px[$y*$IW+$x]) { $cur++ }
    else { if ($cur -gt 0) { $runs += $cur; $cur=0 } }
  }
  if ($cur -gt 0) { $runs += $cur }
  if ($runs.Count -gt 0) { Write-Output ("  y={0,3} runs: {1}" -f $y, ($runs -join ',')) }
}

# 4) glyph bbox in the output (gold inside the box)
$gx0=$IW;$gx1=-1;$gy0=$o.H;$gy1=-1
for ($y=$DY0-10;$y -le $DY1+10;$y++){ for($x=$DX0-10;$x -le $DX1+10;$x++){
  if ($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $o.H) { continue }
  if (IsGold $n.Px[$y*$IW+$x]) { if($x -lt $gx0){$gx0=$x};if($x -gt $gx1){$gx1=$x};if($y -lt $gy0){$gy0=$y};if($y -gt $gy1){$gy1=$y} }
}}
Write-Output ("D) output glyph bbox x[{0}..{1}] y[{2}..{3}]  = {4}x{5}  (original star was 49x38 at 46,35)" -f $gx0,$gx1,$gy0,$gy1,($gx1-$gx0+1),($gy1-$gy0+1))

# 5) alpha sanity
$amin=255;$azero=0
for($i=0;$i -lt $n.Px.Length;$i++){ $a=($n.Px[$i] -shr 24)-band 0xFF; if($a -lt $amin){$amin=$a}; if($a -eq 0){$azero++} }
Write-Output "E) alpha min=$amin zeroPixels=$azero  (all-zero alpha would render the model invisible)"
