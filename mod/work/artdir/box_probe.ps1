# box_probe.ps1 - locate the RightHUD logo box in the capture and classify every pixel
# inside it, then emit a crop PNG (small) for eyeball verification.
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

function Px([int]$x,[int]$y){
  $o=$y*$stride+$x*4
  return @([int]$raw[$o+2],[int]$raw[$o+1],[int]$raw[$o])   # r,g,b
}

# Find the OLIVE+VEGETATION region that is the roundel: scan for the largest contiguous
# block where green dominates and blue is low. Then report its bbox.
# Instead of guessing, empirically scan candidate windows for "lots of olive AND some gold".
$best=$null
for($wx=560;$wx -le 660;$wx+=10){
  for($wy=460;$wy -le 500;$wy+=5){
    $cw=140; $ch=112
    $olive=0;$gold=0;$white=0;$blue=0;$dark=0
    for($y=$wy;$y -lt [Math]::Min($wy+$ch,$H);$y++){
      for($x=$wx;$x -lt [Math]::Min($wx+$cw,$W);$x++){
        $p=Px $x $y; $r=$p[0];$g=$p[1];$b=$p[2]
        $mx=[Math]::Max($r,[Math]::Max($g,$b)); $mn=[Math]::Min($r,[Math]::Min($g,$b))
        if($mx -lt 55){ $dark++ }
        elseif((($mx-$mn) -le 24) -and ($mx -ge 170)){ $white++ }
        elseif($r -gt 130 -and $g -gt 100 -and $b -lt 125 -and ($r-$b) -gt 45){ $gold++ }
        elseif($b -gt $r+15){ $blue++ }
        elseif($g -ge $r -and $g -gt $b){ $olive++ }
      }
    }
    $tot=140*112
    if($null -eq $best -or ($olive+$gold) -gt $best.Score){
      $best=[PSCustomObject]@{X=$wx;Y=$wy;Olive=$olive;Gold=$gold;White=$white;Blue=$blue;Dark=$dark;Score=($olive+$gold);Tot=$tot}
    }
  }
}
"best window: x=$($best.X) y=$($best.Y)   olive=$($best.Olive) gold=$($best.Gold) white=$($best.White) blue=$($best.Blue) dark=$($best.Dark)"
$tot=$best.Tot
"  as % of 140x112=15680: olive={0:N1} gold={1:N1} white={2:N1} blue={3:N1} dark={4:N1}" -f `
  (100.0*$best.Olive/$tot),(100.0*$best.Gold/$tot),(100.0*$best.White/$tot),(100.0*$best.Blue/$tot),(100.0*$best.Dark/$tot)

# crop it out, nearest-neighbour 4x so shapes are legible but file stays small
$x0=$best.X; $y0=$best.Y; $cw=140; $ch=112
$dst=New-Object System.Drawing.Bitmap -ArgumentList ($cw*4),($ch*4)
for($y=0;$y -lt $ch*4;$y++){ for($x=0;$x -lt $cw*4;$x++){
  $sx=$x0+[int]($x/4); $sy=$y0+[int]($y/4)
  if($sx -ge $W){$sx=$W-1}; if($sy -ge $H){$sy=$H-1}
  $o=$sy*$stride+$sx*4
  $dst.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,[int]$raw[$o+2],[int]$raw[$o+1],[int]$raw[$o]))
}}
$outp=Join-Path $ROOT 'mod\work\artdir\logo_box_from_capture.png'
$dst.Save($outp,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"wrote $outp  $((Get-Item $outp).Length) bytes"
