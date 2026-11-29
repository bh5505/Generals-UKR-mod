# star_probe.ps1 - probe the white star seen in capture_half at ~ (368,133)/400x300
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$src=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'))
$W=$src.Width; $H=$src.Height
$rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$d=$src.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride=$d.Stride; $raw=New-Object byte[] ($stride*$H)
[System.Runtime.InteropServices.Marshal]::Copy($d.Scan0,$raw,0,$raw.Length); $src.UnlockBits($d)

# search for bright low-saturation pixels in x 680..780, y 240..300
$x0=9999;$x1=-1;$y0=9999;$y1=-1;$n=0
for($y=230;$y -lt 310;$y++){
  $row=$y*$stride
  for($x=660;$x -lt 800;$x++){
    $o=$row+$x*4; $b0=[int]$raw[$o];$g0=[int]$raw[$o+1];$r0=[int]$raw[$o+2]
    $mx=[Math]::Max($r0,[Math]::Max($g0,$b0));$mn=[Math]::Min($r0,[Math]::Min($g0,$b0))
    if($mx -ge 150 -and ($mx-$mn) -le 30){
      $n++; if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    }
  }
}
"bright-neutral px: $n  bbox x ${x0}..${x1}  y ${y0}..${y1}  ($($x1-$x0+1)x$($y1-$y0+1))"

"--- ascii map of x $($x0-6)..$($x1+6), y $($y0-6)..$($y1+6)  (W=bright neutral, +=mid, .=dark) ---"
for($y=[Math]::Max(0,$y0-6);$y -le [Math]::Min($H-1,$y1+6);$y++){
  $s=''
  for($x=[Math]::Max(0,$x0-6);$x -le [Math]::Min($W-1,$x1+6);$x++){
    $o=$y*$stride+$x*4; $b0=[int]$raw[$o];$g0=[int]$raw[$o+1];$r0=[int]$raw[$o+2]
    $mx=[Math]::Max($r0,[Math]::Max($g0,$b0));$mn=[Math]::Min($r0,[Math]::Min($g0,$b0))
    if($mx -ge 150 -and ($mx-$mn) -le 30){ $s+='W' }
    elseif($mx -ge 90){ $s+='+' }
    elseif($mx -ge 45){ $s+='-' }
    else { $s+='.' }
  }
  "{0,4} {1}" -f $y,$s
}
# sample the actual star colour
$sr=0;$sg=0;$sb=0;$c=0
for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
  $o=$y*$stride+$x*4;$b0=[int]$raw[$o];$g0=[int]$raw[$o+1];$r0=[int]$raw[$o+2]
  $mx=[Math]::Max($r0,[Math]::Max($g0,$b0));$mn=[Math]::Min($r0,[Math]::Min($g0,$b0))
  if($mx -ge 150 -and ($mx-$mn) -le 30){ $sr+=$r0;$sg+=$g0;$sb+=$b0;$c++ }
}}
if($c -gt 0){ "star mean colour = ({0},{1},{2})  #{3:X2}{4:X2}{5:X2}" -f [int]($sr/$c),[int]($sg/$c),[int]($sb/$c),[int]($sr/$c),[int]($sg/$c),[int]($sb/$c) }

# What is the box it sits in?
"--- surrounding 10px ring mean (the box background) ---"
$rr=0;$rg=0;$rb=0;$rc=0
for($y=$y0-4;$y -le $y1+4;$y++){ for($x=$x0-4;$x -le $x1+4;$x++){
  if($x -lt $x0 -and $x -gt $x0-5 -or $x -gt $x1 -and $x -lt $x1+5 -or $y -lt $y0 -and $y -gt $y0-5 -or $y -gt $y1 -and $y -lt $y1+5){
    $o=$y*$stride+$x*4;$rb+=[int]$raw[$o];$rg+=[int]$raw[$o+1];$rr+=[int]$raw[$o+2];$rc++
  }
}}
if($rc -gt 0){ "box bg mean = ({0},{1},{2})" -f [int]($rr/$rc),[int]($rg/$rc),[int]($rb/$rc) }
