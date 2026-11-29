# find_roundel_onscreen.ps1 - is the roundel (blue+gold circular mark) actually visible in
# the captured frame, and at what size? Scans the whole frame for blue-dominant pixels.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$p='C:\Users\libby\Default Project\mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'
$bmp=[System.Drawing.Bitmap]::FromFile($p)
$W=$bmp.Width;$H=$bmp.Height
$rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$d=$bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride=$d.Stride;$raw=New-Object byte[] ($stride*$H)
[System.Runtime.InteropServices.Marshal]::Copy($d.Scan0,$raw,0,$raw.Length);$bmp.UnlockBits($d)

# blue-dominant: strongly blue, moderately saturated
$mask=New-Object 'bool[]' ($W*$H)
for($y=0;$y -lt $H;$y++){
  $ro=$y*$stride
  for($x=0;$x -lt $W;$x++){
    $o=$ro+$x*4; $b0=[int]$raw[$o]; $g0=[int]$raw[$o+1]; $r0=[int]$raw[$o+2]
    if($b0 -gt ($r0+30) -and $b0 -gt 70){ $mask[$y*$W+$x]=$true }
  }
}
$lab=New-Object 'int[]' ($W*$H);$nc=0;$comps=New-Object System.Collections.ArrayList
for($s=0;$s -lt $mask.Length;$s++){
  if(-not $mask[$s] -or $lab[$s] -ne 0){continue}
  $nc++;$q=New-Object System.Collections.Generic.Queue[int];$q.Enqueue($s);$lab[$s]=$nc
  $c=0;$X0=$W;$X1=-1;$Y0=$H;$Y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$c++
    $yy=[int][Math]::Floor($i/$W);$xx=$i-$yy*$W
    if($xx -lt $X0){$X0=$xx};if($xx -gt $X1){$X1=$xx};if($yy -lt $Y0){$Y0=$yy};if($yy -gt $Y1){$Y1=$yy}
    if($xx -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
    if($xx -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
    if($yy -gt 0 -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
    if($yy -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
  }
  if($c -ge 40){ [void]$comps.Add([PSCustomObject]@{Px=$c;X0=$X0;Y0=$Y0;RW=($X1-$X0+1);RH=($Y1-$Y0+1)}) }
}
"blue-dominant components >= 40 px: $($comps.Count)"
$comps | Sort-Object Px -Descending | Select-Object -First 12 | Format-Table -AutoSize
