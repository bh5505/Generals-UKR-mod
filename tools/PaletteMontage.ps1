# PaletteMontage.ps1 - before/after at NATIVE 60x48, plus a 3x enlargement, one row per icon.
# Native size is the point: the brief says judge at 60x48, not at 4x. The 3x row is there only
# to explain what the pixels are doing.
param(
  [string]$DirA = '',
  [string]$DirB = '',
  [string]$Out = '',
  [string[]]$Icons = @('Draw-CommandPost','Draw-Barracks','Draw-ArmourPlant','Draw-ReconDrone','Draw-Liutyi','Draw-RadarUpgrade')
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
if (-not $DirA) { $DirA = Join-Path $ROOT 'mod\work\artdir\pal_olive' }
if (-not $DirB) { $DirB = Join-Path $ROOT 'mod\work\artdir\pal_steel' }
if (-not $Out)  { $Out  = Join-Path $ROOT 'mod\work\artdir\PALETTE-BEFORE-AFTER.png' }

function Load-Bmp([string]$p){
  # decode our own TGA (GDI+ cannot open TGA)
  $bytes=[IO.File]::ReadAllBytes($p)
  $w=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $h=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $tp=[bool]([int]$bytes[17] -band 0x20)
  $bmp=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $d=$bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $stride=$d.Stride; $raw=New-Object byte[] ($stride*$h)
  for($y=0;$y -lt $h;$y++){
    $row=if($tp){$y}else{$h-1-$y}
    for($x=0;$x -lt $w;$x++){
      $o=$off+($row*$w+$x)*4; $d2=$y*$stride+$x*4
      $raw[$d2]=$bytes[$o]; $raw[$d2+1]=$bytes[$o+1]; $raw[$d2+2]=$bytes[$o+2]; $raw[$d2+3]=255
    }
  }
  [System.Runtime.InteropServices.Marshal]::Copy($raw,0,$d.Scan0,$raw.Length); $bmp.UnlockBits($d)
  $bmp
}

$CW=60; $CH=48; $Z=3; $gap=8; $labelH=20
$rowH = ($CH*$Z) + 6
$W = 2*$CW + 6*$gap + ($CW*$Z)*2 + 2*$gap
$H = $labelH + $Icons.Count*$rowH + 10
$dst=New-Object System.Drawing.Bitmap -ArgumentList $W,$H
$g=[System.Drawing.Graphics]::FromImage($dst)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,14,16))
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$fontStyle=[System.Drawing.FontStyle]::Regular
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',([float]10),$fontStyle
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,228,232))
$brDim=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,150,158,166))

# column headers (labels kept short: two 60px columns sit only 68px apart, so a long label
# overwrites its neighbour - the first render printed "BEFORE 60x48" on top of itself)
$g.DrawString('BEF 1x', $font,$br,[float]$gap,[float]3)
$g.DrawString('AFT 1x', $font,$br,[float]($gap*2+$CW),[float]3)
$g.DrawString('BEFORE x'+$Z, $font,$brDim,[float]($gap*3+2*$CW),[float]3)
$g.DrawString('AFTER x'+$Z,  $font,$brDim,[float]($gap*4+2*$CW+$CW*$Z),[float]3)

$y = $labelH + 4
foreach($ic in $Icons){
  $fa = Join-Path $DirA ($ic + '_60.tga')
  $fb = Join-Path $DirB ($ic + '_60.tga')
  if(-not (Test-Path $fa) -or -not (Test-Path $fb)) { Write-Output "  skip $ic"; continue }
  $ba = Load-Bmp $fa
  $bb = Load-Bmp $fb
  $x = $gap
  $g.DrawImage($ba,$x,$y,$CW,$CH); $x += $CW + $gap
  $g.DrawImage($bb,$x,$y,$CW,$CH); $x += $CW + $gap
  $g.DrawImage($ba,$x,$y,$CW*$Z,$CH*$Z); $x += $CW*$Z + $gap
  $g.DrawImage($bb,$x,$y,$CW*$Z,$CH*$Z)
  $ba.Dispose(); $bb.Dispose()
  $y += $rowH
}
$g.Dispose(); $font.Dispose(); $br.Dispose(); $brDim.Dispose()
$dst.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
$fi = Get-Item $Out
Write-Output ("{0}" -f $Out)
Write-Output ("  SIZE: {0} x {1} px   {2:N0} bytes" -f $W,$H,$fi.Length)
