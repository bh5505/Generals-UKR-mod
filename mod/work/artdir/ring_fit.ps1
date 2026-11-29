# ring_fit.ps1 - fit each roundel's OUTER GOLD RING as a connected component.
# The ring is the largest gold blob in the image, so its bbox is the roundel's bbox.
# (Row-span heuristics failed: the ring is interrupted by the wreath, so "widest gold row"
# picked up wreath segments and gave inconsistent radii between the two carriers.)
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
$out = Join-Path $ROOT 'mod\work\artdir\ring_report.txt'
if (Test-Path $out) { Remove-Item $out -Force }
function W([string]$s) { Add-Content -Path $out -Value $s -Encoding ASCII }

function LoadTga([string]$p){
  $bytes=[IO.File]::ReadAllBytes($p)
  $Wd=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $Hd=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $tp=[bool]([int]$bytes[17] -band 0x20)
  $R=New-Object 'int[]' ($Wd*$Hd); $G=New-Object 'int[]' ($Wd*$Hd); $B=New-Object 'int[]' ($Wd*$Hd)
  for($y=0;$y -lt $Hd;$y++){
    $row=if($tp){$y}else{$Hd-1-$y}
    $ro=$off+$row*$Wd*4
    for($x=0;$x -lt $Wd;$x++){ $o=$ro+$x*4; $i=$y*$Wd+$x
      $B[$i]=[int]$bytes[$o]; $G[$i]=[int]$bytes[$o+1]; $R[$i]=[int]$bytes[$o+2] }
  }
  @{ W=$Wd; H=$Hd; R=$R; G=$G; B=$B }
}
function IsGold([int]$r,[int]$g,[int]$b){
  if($r -lt 110){ return $false }
  if(($r-$b) -lt 45){ return $false }
  if($g -lt 70){ return $false }
  return (($g - $b) -gt 25)
}

foreach ($spec in @(
    @{N='ukr_cb_logo.tga';      P='mod\uk\Art\Textures\ukr_cb_logo.tga';      X0=0;   Y0=0;   X1=255; Y1=127 },
    @{N='ukr_ui_factionpage.tga';P='mod\uk\Art\Textures\ukr_ui_factionpage.tga';X0=20; Y0=20; X1=780; Y1=590 }
  )) {
  $im = LoadTga (Join-Path $ROOT $spec.P)
  $Wd=$im.W; $Hd=$im.H
  W ""
  W ("=== " + $spec.N + "  ${Wd}x${Hd}")
  $mask=New-Object 'bool[]' ($Wd*$Hd)
  for($y=$spec.Y0;$y -le [Math]::Min($spec.Y1,$Hd-1);$y++){
    for($x=$spec.X0;$x -le [Math]::Min($spec.X1,$Wd-1);$x++){
      $i=$y*$Wd+$x
      if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){ $mask[$i]=$true }
    }
  }
  $lab=New-Object 'int[]' ($Wd*$Hd); $nc=0; $comps=New-Object System.Collections.ArrayList
  for($s=0;$s -lt $mask.Length;$s++){
    if(-not $mask[$s] -or $lab[$s] -ne 0){ continue }
    $nc++
    $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$nc
    $c=0;$X0=$Wd;$X1=-1;$Y0=$Hd;$Y1=-1
    while($q.Count -gt 0){
      $i=$q.Dequeue(); $c++
      $yy=[int][Math]::Floor($i/$Wd); $xx=$i-$yy*$Wd
      if($xx -lt $X0){$X0=$xx}; if($xx -gt $X1){$X1=$xx}
      if($yy -lt $Y0){$Y0=$yy}; if($yy -gt $Y1){$Y1=$yy}
      $nxL=$xx-1; $nxR=$xx+1; $nyU=$yy-1; $nyD=$yy+1
      if($nxL -ge 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
      if($nxR -lt $Wd -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
      if($nyU -ge 0 -and $mask[$i-$Wd] -and $lab[$i-$Wd] -eq 0){$lab[$i-$Wd]=$nc;$q.Enqueue($i-$Wd)}
      if($nyD -lt $Hd -and $mask[$i+$Wd] -and $lab[$i+$Wd] -eq 0){$lab[$i+$Wd]=$nc;$q.Enqueue($i+$Wd)}
    }
    [void]$comps.Add([PSCustomObject]@{Id=$nc;Px=$c;X0=$X0;Y0=$Y0;X1=$X1;Y1=$Y1;RW=($X1-$X0+1);RH=($Y1-$Y0+1)})
  }
  W ("  gold components: " + $nc)
  $comps | Sort-Object Px -Descending | Select-Object -First 8 | ForEach-Object {
    W ("    id={0,3} px={1,6}  bbox ({2},{3})..({4},{5})  {6}x{7}" -f $_.Id,$_.Px,$_.X0,$_.Y0,$_.X1,$_.Y1,$_.RW,$_.RH)
  }
  $ring = $comps | Sort-Object @{Expression={$_.RW*$_.RH}} -Descending | Select-Object -First 1
  $cx=($ring.X0+$ring.X1)/2.0; $cy=($ring.Y0+$ring.Y1)/2.0
  $rx=($ring.RW)/2.0; $ry=($ring.RH)/2.0
  W ("  RING  centre ({0:N2},{1:N2})  rx {2:N2}  ry {3:N2}  rx/ry {4:N4}  px {5}" -f $cx,$cy,$rx,$ry,($rx/$ry),$ring.Px)

  # the device: largest gold component fully inside rho<0.80
  $inner = $comps | Where-Object {
    $_.Id -ne $ring.Id -and
    ([Math]::Sqrt([Math]::Pow((($_.X0+$_.X1)/2.0-$cx)/$rx,2) + [Math]::Pow((($_.Y0+$_.Y1)/2.0-$cy)/$ry,2)) -lt 0.80)
  } | Sort-Object Px -Descending | Select-Object -First 1
  if($inner){
    W ("  DEVICE id={0} px={1} bbox ({2},{3})..({4},{5}) {6}x{7}" -f $inner.Id,$inner.Px,$inner.X0,$inner.Y0,$inner.X1,$inner.Y1,$inner.RW,$inner.RH)
    W ("    device centre ({0:N2},{1:N2})  as fraction of ring: ({2:N4},{3:N4})" -f (($inner.X0+$inner.X1)/2.0),(($inner.Y0+$inner.Y1)/2.0),(((($inner.X0+$inner.X1)/2.0)-$cx)/$rx),(((($inner.Y0+$inner.Y1)/2.0)-$cy)/$ry))
    W ("    device size   {0:N4} x {1:N4} of ring radii" -f ($inner.RW/(2.0*$rx)),($inner.RH/(2.0*$ry)))
  } else { W "  DEVICE not found" }

  # blue/gold band split: scan rows inside rho<0.75 and find where blue stops dominating
  W "  --- row classification inside rho<0.78 (blue vs gold vs dark), every 5th row ---"
  for($y=[int]($cy-$ry*0.78); $y -le [int]($cy+$ry*0.78); $y+=5){
    if($y -lt 0 -or $y -ge $Hd){ continue }
    $nb=0;$ng=0;$nd=0
    for($x=[int]($cx-$rx*0.78); $x -le [int]($cx+$rx*0.78); $x++){
      if($x -lt 0 -or $x -ge $Wd){ continue }
      $rho=[Math]::Sqrt([Math]::Pow(($x-$cx)/$rx,2) + [Math]::Pow(($y-$cy)/$ry,2))
      if($rho -gt 0.78){ continue }
      $i=$y*$Wd+$x
      if($im.B[$i] -gt $im.R[$i]+18 -and $im.B[$i] -gt 45){ $nb++ }
      elseif(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){ $ng++ }
      else { $nd++ }
    }
    $tot=$nb+$ng+$nd
    if($tot -eq 0){ continue }
    W ("    y={0,4}  blue {1,4} ({2,4:N1}%)  gold {3,4} ({4,4:N1}%)  dark {5,4} ({6,4:N1}%)" -f $y,$nb,(100.0*$nb/$tot),$ng,(100.0*$ng/$tot),$nd,(100.0*$nd/$tot))
  }
}
Write-Output "written to $out"
