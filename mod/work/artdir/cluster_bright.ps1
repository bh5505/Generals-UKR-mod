# cluster_bright.ps1 - find ALL bright-neutral clusters in the frame and report each
# with bbox, size and mean colour. No guessing about where the star is.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$src=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'))
$W=$src.Width; $H=$src.Height
$rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$d=$src.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride=$d.Stride; $raw=New-Object byte[] ($stride*$H)
[System.Runtime.InteropServices.Marshal]::Copy($d.Scan0,$raw,0,$raw.Length); $src.UnlockBits($d)

$mask=New-Object 'bool[]' ($W*$H)
for($y=0;$y -lt $H;$y++){
  $row=$y*$stride
  for($x=0;$x -lt $W;$x++){
    $o=$row+$x*4; $b0=[int]$raw[$o];$g0=[int]$raw[$o+1];$r0=[int]$raw[$o+2]
    $mx=[Math]::Max($r0,[Math]::Max($g0,$b0));$mn=[Math]::Min($r0,[Math]::Min($g0,$b0))
    if(($mx -ge 165) -and (($mx-$mn) -le 40)){ $mask[$y*$W+$x]=$true }
  }
}
$lab=New-Object 'int[]' ($W*$H); $nc=0; $comps=New-Object System.Collections.ArrayList
for($s=0;$s -lt $mask.Length;$s++){
  if(-not $mask[$s] -or $lab[$s] -ne 0){ continue }
  $nc++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$nc
  $c=0;$X0=$W;$X1=-1;$Y0=$H;$Y1=-1;$sr=0;$sg=0;$sb=0
  while($q.Count -gt 0){
    $i=$q.Dequeue(); $c++
    $yy=[int][Math]::Floor($i/$W); $xx=$i-$yy*$W
    $o=$yy*$stride+$xx*4; $sr+=[int]$raw[$o+2];$sg+=[int]$raw[$o+1];$sb+=[int]$raw[$o]
    if($xx -lt $X0){$X0=$xx};if($xx -gt $X1){$X1=$xx};if($yy -lt $Y0){$Y0=$yy};if($yy -gt $Y1){$Y1=$yy}
    if($xx -gt 0     -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($xx -lt $W-1  -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($yy -gt 0     -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($yy -lt $H-1  -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  [void]$comps.Add([PSCustomObject]@{Id=$nc;Px=$c;X0=$X0;X1=$X1;Y0=$Y0;Y1=$Y1;RW=($X1-$X0+1);RH=($Y1-$Y0+1);Mean=("#{0:X2}{1:X2}{2:X2}" -f [int]($sr/$c),[int]($sg/$c),[int]($sb/$c))})
}
"total bright-neutral components: $($comps.Count)"
$comps | Sort-Object Px -Descending | Select-Object -First 15 | Format-Table Id,Px,RW,RH,X0,Y0,X1,Y1,Mean -AutoSize
