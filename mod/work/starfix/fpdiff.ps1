$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\fp\ukr_ui_factionpage.orig.tga')
$IW=$o.W
Write-Output ("sizes: {0}x{1}" -f $o.W,$o.H)
$changed=0
for($i=0;$i -lt $o.Px.Length;$i++){ if($o.Px[$i] -ne $n.Px[$i]){ $changed++ } }
Write-Output "pixels changed: $changed of $($o.Px.Length) ({0:P3})" -f ($changed/[double]$o.Px.Length)

# change bbox + wreath check
$CX=398.5;$CY=297.0
$cx0=$IW;$cx1=-1;$cy0=$o.H;$cy1=-1;$ring=0;$outDisc=0
for($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $i=$y*$IW+$x
  if($o.Px[$i] -eq $n.Px[$i]){continue}
  if($x -lt $cx0){$cx0=$x};if($x -gt $cx1){$cx1=$x};if($y -lt $cy0){$cy0=$y};if($y -gt $cy1){$cy1=$y}
  $rho=[math]::Sqrt([math]::Pow(($x-$CX)/278.0,2)+[math]::Pow(($y-$CY)/213.5,2))
  if($rho -gt 0.80){ $ring++ }
  if($rho -gt 1.02){ $outDisc++ }
}}
Write-Output ("change bbox: x[{0}..{1}] y[{2}..{3}] = {4}x{5}" -f $cx0,$cx1,$cy0,$cy1,($cx1-$cx0+1),($cy1-$cy0+1))
Write-Output "changes in outer wreath (rho>0.80): $ring   (must be 0)"
Write-Output "changes outside the disc (rho>1.02): $outDisc   (must be 0)"

# alpha + header
$amin=255;$az=0
for($i=0;$i -lt $n.Px.Length;$i++){ $a=($n.Px[$i] -shr 24)-band 0xFF; if($a -lt $amin){$amin=$a}; if($a -eq 0){$az++} }
Write-Output "alpha min=$amin zero=$az"
$bo=[System.IO.File]::ReadAllBytes((Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga'))
$bn=[System.IO.File]::ReadAllBytes((Join-Path $ROOT 'mod\work\starfix\fp\ukr_ui_factionpage.orig.tga'))
$same=$true; for($i=0;$i -lt 18;$i++){ if($bo[$i] -ne $bn[$i]){ $same=$false } }
Write-Output ("18-byte header identical: {0} (desc 0x{1:X2})  bytes {2} -> {3}" -f $same,$bn[17],$bo.Length,$bn.Length)
