# probe_logobox.ps1 - fine-grained look at the Command Bar logo box in the capture.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$f = Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'
$bmp=[System.Drawing.Bitmap]::FromFile($f)
$W=$bmp.Width; $H=$bmp.Height
$rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$d=$bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride=$d.Stride; $raw=New-Object byte[] ($stride*$H)
[System.Runtime.InteropServices.Marshal]::Copy($d.Scan0,$raw,0,$raw.Length); $bmp.UnlockBits($d)

# Find the extent of "gold-ish" (r>140,g>110,b<110) pixels in the strip to bound the roundel
$x0=9999;$x1=-1;$y0=9999;$y1=-1;$n=0
for($y=460;$y -lt 600;$y++){
  $row=$y*$stride
  for($x=540;$x -lt 800;$x++){
    $o=$row+$x*4; $b0=[int]$raw[$o]; $g0=[int]$raw[$o+1]; $r0=[int]$raw[$o+2]
    if($r0 -gt 140 -and $g0 -gt 110 -and $b0 -lt 120 -and ($r0-$b0) -gt 50){
      $n++; if($x -lt $x0){$x0=$x}; if($x -gt $x1){$x1=$x}; if($y -lt $y0){$y0=$y}; if($y -gt $y1){$y1=$y}
    }
  }
}
"gold-ish in logo area: $n px  bbox x ${x0}..${x1}  y ${y0}..${y1}"

# For every row in the bbox, print a compact run-length of the row so shape is visible as text.
"--- row signature (chars: . dark, o olive, B blue, G gold, W white) ---"
for($y=$y0;$y -le $y1;$y++){
  $s=''
  for($x=$x0;$x -le $x1;$x++){
    $o=$y*$stride+$x*4; $b0=[int]$raw[$o]; $g0=[int]$raw[$o+1]; $r0=[int]$raw[$o+2]
    $mx=[Math]::Max($r0,[Math]::Max($g0,$b0)); $mn=[Math]::Min($r0,[Math]::Min($g0,$b0))
    $ch='.'
    if($mx -lt 60){ $ch='.' }
    elseif((($mx-$mn) -le 26) -and ($mx -ge 175)){ $ch='W' }
    elseif($r0 -gt 130 -and $g0 -gt 100 -and $b0 -lt 125){ $ch='G' }
    elseif($b0 -gt $r0+18){ $ch='B' }
    elseif($g0 -ge $r0 -and $g0 -ge $b0){ $ch='o' }
    else { $ch=',' }
    $s += $ch
  }
  "{0,4} {1}" -f $y,$s
}
