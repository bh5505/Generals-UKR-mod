# zoom_rect.ps1 - zoom any rect of a TGA to PNG.
param([string]$In,[string]$Out,[int]$X0,[int]$Y0,[int]$CW,[int]$CH,[int]$Z=8)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$b=[IO.File]::ReadAllBytes($In)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
$dst=New-Object System.Drawing.Bitmap -ArgumentList ($CW*$Z),($CH*$Z)
for($y=0;$y -lt $CH*$Z;$y++){
  $sy=$Y0+[int]($y/$Z); if($sy -ge $H){$sy=$H-1}
  $row = if($top){$sy}else{$H-1-$sy}
  for($x=0;$x -lt $CW*$Z;$x++){
    $sx=$X0+[int]($x/$Z); if($sx -ge $W){$sx=$W-1}
    $o=$off+($row*$W+$sx)*4
    $dst.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,[int]$b[$o+2],[int]$b[$o+1],[int]$b[$o]))
  }
}
$dst.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"$Out $((Get-Item $Out).Length) bytes"
