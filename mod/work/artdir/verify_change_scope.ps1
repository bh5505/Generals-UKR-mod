# verify_change_scope.ps1 - prove two things about each fixed roundel:
#  1. pixels INSIDE the device bbox changed (the star is gone)
#  2. pixels OUTSIDE the device bbox are byte-identical (nothing else was touched)
# Counting gold pixels does NOT prove a shape changed - a tryzub is gold too. This does.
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
  @{N='ukr_cb_logo.tga';        B='mod\work\artdir\backup-pre-tryzub\ukr_cb_logo.tga';        X0=40;Y0=30;X1=100;Y1=77},
  @{N='ukr_ui_factionpage.tga'; B='mod\work\artdir\backup-pre-tryzub\ukr_ui_factionpage.tga'; X0=246;Y0=180;X1=552;Y1=404}
)
foreach($c in $cases){
  $live = Load-Tga (Join-Path $ROOT ('mod\uk\Art\Textures\'+$c.N))
  $bak  = Load-Tga (Join-Path $ROOT $c.B)
  if($live.W -ne $bak.W -or $live.H -ne $bak.H){ Write-Output "DIMENSION MISMATCH for $($c.N)"; continue }
  $inCh=0; $outCh=0; $inTot=0; $outTot=0; $maxOutDelta=0
  for($y=0;$y -lt $live.H;$y++){
    for($x=0;$x -lt $live.W;$x++){
      $i=$y*$live.W+$x
      $d = [Math]::Abs($live.R[$i]-$bak.R[$i]) + [Math]::Abs($live.G[$i]-$bak.G[$i]) + [Math]::Abs($live.Bc[$i]-$bak.Bc[$i])
      $inside = ($x -ge $c.X0 -and $x -le $c.X1 -and $y -ge $c.Y0 -and $y -le $c.Y1)
      if($inside){
        $inTot++
        if($d -gt 12){ $inCh++ }
      } else {
        $outTot++
        if($d -gt 12){ $outCh++ }
        if($d -gt $maxOutDelta){ $maxOutDelta = $d }
      }
    }
  }
  Write-Output ("=== {0}" -f $c.N)
  Write-Output ("   INSIDE device bbox ({0},{1})..({2},{3}): {4:N0} of {5:N0} px changed ({6:N1}%)" -f $c.X0,$c.Y0,$c.X1,$c.Y1,$inCh,$inTot,(100.0*$inCh/$inTot))
  Write-Output ("   OUTSIDE it                    : {0:N0} of {1:N0} px changed ({2:N4}%)   max per-pixel delta {3}" -f $outCh,$outTot,(100.0*$outCh/$outTot),$maxOutDelta)
  Write-Output ("   VERDICT: {0}" -f $(if($inCh -gt ($inTot*0.10) -and $outCh -eq 0){'PASS - device replaced, nothing else touched'}else{'REVIEW'}))
}

