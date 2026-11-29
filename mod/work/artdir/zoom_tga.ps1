# zoom_tga.ps1 - crop any TGA rect to PNG at zoom.
param([string]$In,[string]$Out,[int]$X0,[int]$Y0,[int]$CW,[int]$CH,[int]$Z=2)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$bytes=[IO.File]::ReadAllBytes($In)
$W=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $H=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
$off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
$dst=New-Object System.Drawing.Bitmap -ArgumentList ($CW*$Z),($CH*$Z)
for($y=0;$y -lt $CH*$Z;$y++){
  $sy=$Y0+[int]($y/$Z); if($sy -lt 0){$sy=0}; if($sy -ge $H){$sy=$H-1}
  $row=if($top){$sy}else{$H-1-$sy}
  for($x=0;$x -lt $CW*$Z;$x++){
    $sx=$X0+[int]($x/$Z); if($sx -lt 0){$sx=0}; if($sx -ge $W){$sx=$W-1}
    $o=$off+($row*$W+$sx)*4
    $dst.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,[int]$bytes[$o+2],[int]$bytes[$o+1],[int]$bytes[$o]))
  }
}
$dst.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"$Out $((Get-Item $Out).Length) bytes ${CW}x${CH} -> $($CW*$Z)x$($CH*$Z)"
