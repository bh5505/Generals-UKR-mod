# measure_roundel2.ps1 - clean measurement of the roundel geometry in both carriers.
# Writes a plain text report; no function returns (that was the previous script's bug).
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
$out = Join-Path $ROOT 'mod\work\artdir\roundel_report.txt'
if (Test-Path $out) { Remove-Item $out -Force }
function W([string]$s) { Add-Content -Path $out -Value $s -Encoding ASCII }

function LoadTga([string]$p){
  $bytes=[IO.File]::ReadAllBytes($p)
  $W=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $H=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
  $R=New-Object 'int[]' ($W*$H); $G=New-Object 'int[]' ($W*$H); $B=New-Object 'int[]' ($W*$H)
  for($y=0;$y -lt $H;$y++){
    $row=if($top){$y}else{$H-1-$y}
    $ro=$off+$row*$W*4
    for($x=0;$x -lt $W;$x++){
      $o=$ro+$x*4; $i=$y*$W+$x
      $B[$i]=[int]$bytes[$o]; $G[$i]=[int]$bytes[$o+1]; $R[$i]=[int]$bytes[$o+2]
    }
  }
  @{ W=$W; H=$H; R=$R; G=$G; B=$B; Desc=[int]$bytes[17] }
}
function IsGold([int]$r,[int]$g,[int]$b){
  if($r -lt 110){ return $false }
  if(($r-$b) -lt 45){ return $false }
  if($g -lt 70){ return $false }
  return (($g - $b) -gt 25)
}
function IsBlue([int]$r,[int]$g,[int]$b){ return ($b -gt ($r + 18) -and $b -gt 45) }

$targets = @(
  @{ P=(Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga');      SW=256; SH=128 },
  @{ P=(Join-Path $ROOT 'mod\uk\Art\Textures\ukr_ui_factionpage.tga'); SW=800; SH=600 }
)
$results = @()
foreach ($t in $targets) {
  $im = LoadTga $t.P
  $W=$im.W; $H=$im.H
  W ""
  W ("=== " + (Split-Path $t.P -Leaf) + "  ${W}x${H}  desc=0x" + ("{0:X2}" -f $im.Desc))
  $gx0=$W;$gx1=-1;$gy0=$H;$gy1=-1
  for($y=0;$y -lt [Math]::Min($t.SH,$H);$y++){
    for($x=0;$x -lt [Math]::Min($t.SW,$W);$x++){
      $i=$y*$W+$x
      if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){
        if($x -lt $gx0){$gx0=$x}; if($x -gt $gx1){$gx1=$x}
        if($y -lt $gy0){$gy0=$y}; if($y -gt $gy1){$gy1=$y}
      }
    }
  }
  $cx=($gx0+$gx1)/2.0; $cy=($gy0+$gy1)/2.0
  $rx=($gx1-$gx0+1)/2.0; $ry=($gy1-$gy0+1)/2.0
  W ("  gold bbox     x ${gx0}..${gx1}   y ${gy0}..${gy1}")
  W ("  centre        ({0:N2}, {1:N2})" -f $cx,$cy)
  W ("  radii         rx {0:N2}  ry {1:N2}   rx/ry {2:N4}" -f $rx,$ry,($rx/$ry))

  # blue field extent
  $bx0=$W;$bx1=-1;$by0=$H;$by1=-1;$nb=0
  for($y=0;$y -lt [Math]::Min($t.SH,$H);$y++){
    for($x=0;$x -lt [Math]::Min($t.SW,$W);$x++){
      $i=$y*$W+$x
      if(IsBlue $im.R[$i] $im.G[$i] $im.B[$i]){
        $nb++
        if($x -lt $bx0){$bx0=$x}; if($x -gt $bx1){$bx1=$x}
        if($y -lt $by0){$by0=$y}; if($y -gt $by1){$by1=$y}
      }
    }
  }
  W ("  blue field    $nb px   x ${bx0}..${bx1}   y ${by0}..${by1}")
  if($by1 -ge 0){
    W ("  blue top    at {0:N4} of roundel height (0=top,+1=bottom, relative to centre)" -f (($by0-$cy)/$ry))
    W ("  blue bottom at {0:N4} of roundel height" -f (($by1-$cy)/$ry))
  }
  # horizontal scan through the centre
  $step=[Math]::Max(1,[int]($rx/30))
  $sv=''
  for($d=-[int]$rx;$d -le [int]$rx;$d+=$step){
    $x=[int][Math]::Round($cx+$d); if($x -lt 0 -or $x -ge $W){ continue }
    $i=[int][Math]::Round($cy)*$W+$x
    if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){ $sv+='G' }
    elseif(IsBlue $im.R[$i] $im.G[$i] $im.B[$i]){ $sv+='B' }
    else { $sv+='.' }
  }
  W ("  horiz scan    |$sv|")
  $sv2=''
  for($d=-[int]$ry;$d -le [int]$ry;$d+=$step){
    $y=[int][Math]::Round($cy+$d); if($y -lt 0 -or $y -ge $H){ continue }
    $i=$y*$W+[int][Math]::Round($cx)
    if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){ $sv2+='G' }
    elseif(IsBlue $im.R[$i] $im.G[$i] $im.B[$i]){ $sv2+='B' }
    else { $sv2+='.' }
  }
  W ("  vert  scan    |$sv2|")
  $results += [PSCustomObject]@{ Name=(Split-Path $t.P -Leaf); CX=$cx; CY=$cy; RX=$rx; RY=$ry }
}
W ""
W "=== relationship ==="
if ($results.Count -eq 2) {
  W ("  rx ratio   {0:N4}" -f ($results[1].RX / $results[0].RX))
  W ("  ry ratio   {0:N4}" -f ($results[1].RY / $results[0].RY))
  W ("  centre ratio ({0:N4}, {1:N4})" -f ($results[1].CX / [Math]::Max($results[0].CX,0.001)), ($results[1].CY / [Math]::Max($results[0].CY,0.001)))
}
Write-Output "report written to $out"
