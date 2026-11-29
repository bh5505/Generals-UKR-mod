# atlas_view.ps1 - render a TGA atlas to PNG at a given zoom (true-colour, manual decode).
param([string]$In,[string]$Out,[int]$Z=2)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$b=[IO.File]::ReadAllBytes($In)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
$src=New-Object System.Drawing.Bitmap -ArgumentList $W,$H
$rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$d=$src.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride=$d.Stride; $raw=New-Object byte[] ($stride*$H)
for($y=0;$y -lt $H;$y++){
  $row = if($top){$y}else{$H-1-$y}
  for($x=0;$x -lt $W;$x++){
    $o=$off+($row*$W+$x)*4; $d2=$y*$stride+$x*4
    $raw[$d2]=$b[$o]; $raw[$d2+1]=$b[$o+1]; $raw[$d2+2]=$b[$o+2]; $raw[$d2+3]=255
  }
}
[System.Runtime.InteropServices.Marshal]::Copy($raw,0,$d.Scan0,$raw.Length); $src.UnlockBits($d)

$dst=New-Object System.Drawing.Bitmap -ArgumentList ($W*$Z),($H*$Z)
$g=[System.Drawing.Graphics]::FromImage($dst)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$g.DrawImage($src,0,0,($W*$Z),($H*$Z)); $g.Dispose(); $src.Dispose()
$dst.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"$Out  $((Get-Item $Out).Length) bytes  ${W}x${H} -> $($W*$Z)x$($H*$Z)"
