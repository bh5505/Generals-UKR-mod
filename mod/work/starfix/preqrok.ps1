$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }

# The pre-Grok page (desc 0x08) was written by UiLogo.ps1. Does it have the star?
$img = ReadTga (Join-Path $ROOT 'mod\work\art\backup-before-grok\ukr_ui_factionpage.tga')
$IW=$img.W;$IH=$img.H
Write-Output "pre-Grok factionpage: ${IW}x${IH}"
Write-Output "=== coarse luminance, 1 char = 16x16, whole page ==="
$ramp=' .:-=+*oO#@'
for($y=0;$y -lt $IH;$y+=16){
  $s=''
  for($x=0;$x -lt $IW;$x+=16){
    $sum=0;$n=0
    for($yy=$y;$yy -lt [math]::Min($y+16,$IH);$yy+=4){ for($xx=$x;$xx -lt [math]::Min($x+16,$IW);$xx+=4){
      $p=$img.Px[$yy*$IW+$xx]
      $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
      $sum += 0.299*$r+0.587*$g+0.114*$b; $n++
    }}
    $L = if($n -gt 0){$sum/$n}else{0}
    $s += $ramp[[math]::Min(10,[int]($L/25.6))]
  }
  Write-Output $s
}
Write-Output ""
# gold components in the middle
Write-Output "=== gold components (whole page) ==="
$mask=New-Object 'bool[]' ($IW*$IH)
for($i=0;$i -lt $mask.Length;$i++){ $mask[$i]=IsGold $img.Px[$i] }
$lab=New-Object 'int[]' ($IW*$IH);$nc=0;$comps=@()
for($s2=0;$s2 -lt $mask.Length;$s2++){
  if(-not $mask[$s2] -or $lab[$s2] -ne 0){continue}
  $nc++;$q=New-Object System.Collections.Generic.Queue[int];$q.Enqueue($s2);$lab[$s2]=$nc
  $c=0;$x0=$IW;$x1=-1;$y0=$IH;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$c++;$y=[int][math]::Floor($i/$IW);$x=$i-$y*$IW
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($x -lt $IW-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($y -gt 0 -and $mask[$i-$IW] -and $lab[$i-$IW] -eq 0){$lab[$i-$IW]=$nc;$q.Enqueue($i-$IW)}
    if($y -lt $IH-1 -and $mask[$i+$IW] -and $lab[$i+$IW] -eq 0){$lab[$i+$IW]=$nc;$q.Enqueue($i+$IW)}
  }
  if($c -ge 200){ $comps += [PSCustomObject]@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)} }
}
$comps | Sort-Object Px -Descending | Select-Object -First 8 | Format-Table -AutoSize | Out-String -Width 200
