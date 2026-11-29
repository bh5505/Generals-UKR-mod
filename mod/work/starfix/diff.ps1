$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\t56\ukr_cb_logo.orig.tga')
$IW=$o.W
function IsDark($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return ((0.299*$r+0.587*$g+0.114*$b) -lt 80) }

# KEY TEST: every pixel OUTSIDE the star hole must be BYTE-IDENTICAL.
# The hole is what changed; anything else changing is a defect.
$changed = 0
$changedPx = @()
for($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $i=$y*$IW+$x
  if($o.Px[$i] -ne $n.Px[$i]){
    $changed++
    if($changedPx.Count -lt 40000){ $changedPx += $i }
  }
}}
Write-Output "pixels changed total: $changed"

# bbox of the change
$cx0=$IW;$cx1=-1;$cy0=$o.H;$cy1=-1
foreach($i in $changedPx){
  $y=[int][math]::Floor($i/$IW); $x=$i-$y*$IW
  if($x -lt $cx0){$cx0=$x};if($x -gt $cx1){$cx1=$x}
  if($y -lt $cy0){$cy0=$y};if($y -gt $cy1){$cy1=$y}
}
Write-Output ("change bbox: x[{0}..{1}] y[{2}..{3}] = {4}x{5}" -f $cx0,$cx1,$cy0,$cy1,($cx1-$cx0+1),($cy1-$cy0+1))

# is every change within the documented hole radius (<=34 around 70,55.4)?
$outR=0
foreach($i in $changedPx){
  $y=[int][math]::Floor($i/$IW); $x=$i-$y*$IW
  $d=[math]::Sqrt([math]::Pow($x-70.0,2)+[math]::Pow($y-55.43,2))
  if($d -gt 36.0){ $outR++ }
}
Write-Output "changes OUTSIDE radius 36 of the device centroid: $outR  (must be 0)"

# the wreath must be untouched: count gold pixels on the ring bbox border
$ring=0
for($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $i=$y*$IW+$x
  if($o.Px[$i] -ne $n.Px[$i]){
    # is it in the outer wreath zone (rho>0.80 of the ellipse)?
    $rho=[math]::Sqrt([math]::Pow(($x-70.0)/48.5,2)+[math]::Pow(($y-54.5)/39.0,2))
    if($rho -gt 0.80){ $ring++ }
  }
}}
Write-Output "changes in the outer wreath (rho>0.80): $ring  (must be 0)"
