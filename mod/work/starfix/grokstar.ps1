$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
Add-Type -AssemblyName System.Drawing

$bmp=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\work\art\grok-opt\UkrCB_Logo.png'))
$w=$bmp.Width;$h=$bmp.Height
$g=New-Object 'bool[]' ($w*$h)
for($y=0;$y -lt $h;$y++){for($x=0;$x -lt $w;$x++){
  $c=$bmp.GetPixel($x,$y)
  if($c.A -ge 128 -and $c.R -gt 130 -and $c.G -gt 100 -and $c.B -lt 135 -and ($c.R-$c.B) -gt 60){ $g[$y*$w+$x]=$true }
}}
$bmp.Dispose()
$tot=0; for($i=0;$i -lt $g.Length;$i++){ if($g[$i]){$tot++} }
Write-Output "gold px: $tot of $($w*$h)"

# centroid of ALL gold
$sx=0.0;$sy=0.0
for($y=0;$y -lt $h;$y++){for($x=0;$x -lt $w;$x++){ if($g[$y*$w+$x]){$sx+=$x;$sy+=$y} }}
$cx=$sx/$tot; $cy=$sy/$tot
Write-Output ("gold centroid ({0:N2},{1:N2})" -f $cx,$cy)

# radial profile from centroid: find 5-fold peaks
Write-Output "=== radial max-radius profile (5 deg steps) ==="
$rad=@()
for($deg=0;$deg -lt 360;$deg+=5){
  $t2=$deg*[math]::PI/180.0
  $hit=0
  for($r=70;$r -ge 1;$r--){
    $x=[int][math]::Round($cx+$r*[math]::Sin($t2)); $y=[int][math]::Round($cy-$r*[math]::Cos($t2))
    if($x -lt 0 -or $x -ge $w -or $y -lt 0 -or $y -ge $h){continue}
    if($g[$y*$w+$x]){ $hit=$r; break }
  }
  $rad += $hit
}
$s=''
foreach($v in $rad){ $s += if($v -ge 40){'#'} elseif($v -ge 20){'+'} elseif($v -gt 0){'.'} else {' '} }
Write-Output $s
$mx=($rad|Measure-Object -Maximum).Maximum; $mn=($rad|Measure-Object -Minimum).Minimum
Write-Output ("max=$mx min=$mn ratio={0:N2}" -f ($mx/[double][math]::Max(1,$mn)))
