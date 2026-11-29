# ART-GlyphProfile.ps1 - measure the tryzub glyph inside a TGA (or PNG) and report the
# proportions that matter, so a vector render can be checked against artist art.
# Glyph = pixels whose colour is close to $Hex, inside an optional crop.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [string]$Hex = 'FFD700',
  [int]$Tol = 70,
  [int]$X0 = -1, [int]$Y0 = -1, [int]$X1 = -1, [int]$Y1 = -1
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$ext = [System.IO.Path]::GetExtension($File).ToLower()
$px = $null; $W=0; $H=0
if ($ext -eq '.tga') {
  $b = [System.IO.File]::ReadAllBytes($File)
  $W = ([int]$b[12] -bor ([int]$b[13] -shl 8)); $H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
  $off = 18 + [int]$b[0]; $top = [bool]([int]$b[17] -band 0x20); $bpp=[int]$b[16]
  if ($bpp -ne 32 -and $bpp -ne 24) { throw "bpp $bpp" }
  $st = if ($bpp -eq 32) { 4 } else { 3 }
  $px = New-Object 'int[]' ($W*$H)
  for($y=0;$y -lt $H;$y++){ $row = if($top){$y}else{$H-1-$y}
    for($x=0;$x -lt $W;$x++){ $o=$off+($row*$W+$x)*$st
      $px[$y*$W+$x] = ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o] } }
} else {
  $bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $File))
  $W=$bmp.Width; $H=$bmp.Height; $px = New-Object 'int[]' ($W*$H)
  for($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){ $c=$bmp.GetPixel($x,$y)
    $px[$y*$W+$x] = ([int]$c.R -shl 16) -bor ([int]$c.G -shl 8) -bor [int]$c.B } }
  $bmp.Dispose()
}
if ($X0 -lt 0) { $X0=0 }; if ($Y0 -lt 0) { $Y0=0 }
if ($X1 -lt 0) { $X1=$W-1 }; if ($Y1 -lt 0) { $Y1=$H-1 }
$tr=[Convert]::ToInt32($Hex.Substring(0,2),16); $tg=[Convert]::ToInt32($Hex.Substring(2,2),16); $tb=[Convert]::ToInt32($Hex.Substring(4,2),16)
$gx0=$W; $gx1=-1; $gy0=$H; $gy1=-1
for($y=$Y0;$y -le $Y1;$y++){ for($x=$X0;$x -le $X1;$x++){
  $v=$px[$y*$W+$x]; $r=($v -shr 16)-band 0xFF; $g=($v -shr 8)-band 0xFF; $b2=$v -band 0xFF
  if ([Math]::Abs($r-$tr) -le $Tol -and [Math]::Abs($g-$tg) -le $Tol -and [Math]::Abs($b2-$tb) -le $Tol) {
    if($x -lt $gx0){$gx0=$x}; if($x -gt $gx1){$gx1=$x}; if($y -lt $gy0){$gy0=$y}; if($y -gt $gy1){$gy1=$y} } } }
if ($gx1 -lt 0) { throw "no glyph pixels near #$Hex" }
$gw=$gx1-$gx0+1; $gh=$gy1-$gy0+1
"glyph bbox ($gx0,$gy0)..($gx1,$gy1) = ${gw}x${gh}   aspect w/h = $([Math]::Round($gw/[double]$gh,3))"
"`nrow-width profile (rel y, width as fraction of glyph WIDTH):"
for($y=$gy0;$y -le $gy1;$y++){
  $c0=-1;$c1=-1;$n=0
  for($x=$gx0;$x -le $gx1;$x++){ $v=$px[$y*$W+$x]; $r=($v -shr 16)-band 0xFF; $g=($v -shr 8)-band 0xFF; $b2=$v -band 0xFF
    if ([Math]::Abs($r-$tr) -le $Tol -and [Math]::Abs($g-$tg) -le $Tol -and [Math]::Abs($b2-$tb) -le $Tol) {
      if($c0 -lt 0){$c0=$x}; $c1=$x; $n++ } }
  # count runs
  $runs=0; $inr=$false
  for($x=$gx0;$x -le $gx1;$x++){ $v=$px[$y*$W+$x]; $r=($v -shr 16)-band 0xFF; $g=($v -shr 8)-band 0xFF; $b2=$v -band 0xFF
    $isg = ([Math]::Abs($r-$tr) -le $Tol -and [Math]::Abs($g-$tg) -le $Tol -and [Math]::Abs($b2-$tb) -le $Tol)
    if($isg -and -not $inr){ $runs++; $inr=$true } elseif(-not $isg){ $inr=$false } }
  "  y={0,3} rel={1,5:P1}  span {2,3}..{3,-3} n={4,3} runs={5}" -f $y,(($y-$gy0)/[double][Math]::Max(1,($gh-1))),$c0,$c1,$n,$runs
}
