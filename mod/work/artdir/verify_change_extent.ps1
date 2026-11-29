# verify_change_extent.ps1 - the definitive scope check. Find the bbox of ALL changed pixels
# and prove it is confined to the device area (a small, connected region near the roundel
# centre). Anything changed far from the centre would be an unintended edit.
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
function Load-Tga([string]$p){
  $bytes=[IO.File]::ReadAllBytes($p)
  $w=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $h=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
  $R=New-Object 'int[]' ($w*$h);$G=New-Object 'int[]' ($w*$h);$Bc=New-Object 'int[]' ($w*$h)
  for($y=0;$y -lt $h;$y++){
    $row=if($top){$y}else{$h-1-$y}
    for($x=0;$x -lt $w;$x++){ $o=$off+($row*$w+$x)*4; $i=$y*$w+$x
      $Bc[$i]=[int]$bytes[$o];$G[$i]=[int]$bytes[$o+1];$R[$i]=[int]$bytes[$o+2] }
  }
  @{W=$w;H=$h;R=$R;G=$G;Bc=$Bc}
}
$cases=@(
  @{N='ukr_cb_logo.tga';        B='mod\work\artdir\backup-pre-tryzub\ukr_cb_logo.tga';        CX=70; CY=54.5; RX=48.5; RY=39.0},
  @{N='ukr_ui_factionpage.tga'; B='mod\work\artdir\backup-pre-tryzub\ukr_ui_factionpage.tga'; CX=398.5; CY=297.0; RX=278.0; RY=213.5}
)
foreach($c in $cases){
  $live = Load-Tga (Join-Path $ROOT ('mod\uk\Art\Textures\'+$c.N))
  $bak  = Load-Tga (Join-Path $ROOT $c.B)
  $x0=$live.W;$x1=-1;$y0=$live.H;$y1=-1;$n=0
  $minRho=99.0;$maxRho=0.0
  for($y=0;$y -lt $live.H;$y++){
    for($x=0;$x -lt $live.W;$x++){
      $i=$y*$live.W+$x
      $d=[Math]::Abs($live.R[$i]-$bak.R[$i])+[Math]::Abs($live.G[$i]-$bak.G[$i])+[Math]::Abs($live.Bc[$i]-$bak.Bc[$i])
      if($d -le 12){ continue }
      $n++
      if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
      $rho=[Math]::Sqrt([Math]::Pow(($x-$c.CX)/$c.RX,2)+[Math]::Pow(($y-$c.CY)/$c.RY,2))
      if($rho -lt $minRho){$minRho=$rho}; if($rho -gt $maxRho){$maxRho=$rho}
    }
  }
  $tot=$live.W*$live.H
  Write-Output ("=== {0}   {1}x{2}   ({3:N0} px total)" -f $c.N,$live.W,$live.H,$tot)
  Write-Output ("   changed px      : {0:N0}  ({1:N3}% of the sheet)" -f $n,(100.0*$n/$tot))
  Write-Output ("   changed bbox    : ({0},{1})..({2},{3})   {4}x{5}" -f $x0,$y0,$x1,$y1,($x1-$x0+1),($y1-$y0+1))
  Write-Output ("   rho of changes  : {0:N3} .. {1:N3}   (roundel edge is rho 1.0)" -f $minRho,$maxRho)
  $ok = ($maxRho -lt 0.95) -and ($n -gt 500)
  Write-Output ("   VERDICT: {0}" -f $(if($ok){'PASS - every changed pixel is inside the device well within the ring'}else{'REVIEW'}))
  Write-Output ""
}
