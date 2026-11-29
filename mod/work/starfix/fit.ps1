$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
Add-Type -AssemblyName System.Drawing
$bmp=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\artwork\emblems\tryzub.png'))
$iw=$bmp.Width;$ih=$bmp.Height
$al=New-Object 'byte[]' ($iw*$ih)
$minx=$iw;$maxx=-1;$miny=$ih;$maxy=-1
for($y=0;$y -lt $ih;$y++){for($x=0;$x -lt $iw;$x++){ $a=$bmp.GetPixel($x,$y).A;$al[$y*$iw+$x]=$a
  if($a -gt 8){if($x -lt $minx){$minx=$x};if($x -gt $maxx){$maxx=$x};if($y -lt $miny){$miny=$y};if($y -gt $maxy){$maxy=$y}}}}
$bmp.Dispose()
$cw=$maxx-$minx+1;$ch=$maxy-$miny+1
Write-Output "glyph ${cw}x${ch}"

function FitAt([int]$targetH){
  $tw=[int][Math]::Max(1,[Math]::Round($targetH*($cw/[double]$ch)))
  $out=New-Object 'byte[]' ($tw*$targetH)
  for($y=0;$y -lt $targetH;$y++){
    $sy0=[int][Math]::Floor($y*$ch/[double]$targetH);$sy1=[int][Math]::Ceiling(($y+1)*$ch/[double]$targetH)
    if($sy1 -le $sy0){$sy1=$sy0+1}
    for($x=0;$x -lt $tw;$x++){
      $sx0=[int][Math]::Floor($x*$cw/[double]$tw);$sx1=[int][Math]::Ceiling(($x+1)*$cw/[double]$tw)
      if($sx1 -le $sx0){$sx1=$sx0+1}
      $s=0;$n=0
      for($yy=$sy0;$yy -lt $sy1;$yy++){if($yy -ge $ch){break}
        for($xx=$sx0;$xx -lt $sx1;$xx++){if($xx -ge $cw){break};$s+=$al[($miny+$yy)*$iw+($minx+$xx)];$n++}}
      $out[$y*$tw+$x]=if($n -gt 0){[byte][int]($s/$n)}else{[byte]0}
    }
  }
  # solid fraction at alpha>128
  $c=0; for($i=0;$i -lt $out.Length;$i++){ if($out[$i] -gt 128){$c++} }
  # minimum stem width: narrowest run of alpha>128 in the middle rows
  $minRun=999
  for($y=[int]($targetH*0.45);$y -le [int]($targetH*0.65);$y++){
    $run=0
    for($x=0;$x -lt $tw;$x++){
      if($out[$y*$tw+$x] -gt 128){$run++} else { if($run -gt 0 -and $run -lt $minRun){$minRun=$run}; $run=0 }
    }
    if($run -gt 0 -and $run -lt $minRun){$minRun=$run}
  }
  return @{W=$tw;H=$targetH;Solid=$c;MinRun=$minRun}
}
Write-Output "`n h  ->  w x h   solid  minStem"
foreach($h in 34,37,40,43,46,49,52,55,58){
  $r=FitAt $h
  Write-Output ("{0,3} -> {1,3} x {2,3}  {3,5}  {4,3}" -f $h,$r.W,$r.H,$r.Solid,$r.MinRun)
}
