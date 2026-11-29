# native_size_check.ps1 - render the roundel at the ACTUAL sizes the game draws it and at a
# small multiple, so legibility is judged at real size not at 7x.
param(
  [string]$A, [string]$B, [string]$Out, [int]$X0=10,[int]$Y0=6,[int]$CW=120,[int]$CH=96
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
function Load-Tga([string]$p){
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
$srcA = Load-Tga $A
$srcB = Load-Tga $B
# crop the roundel from each at native pixel size
$cA = New-Object System.Drawing.Bitmap -ArgumentList $CW,$CH
$gA = [System.Drawing.Graphics]::FromImage($cA)
$gA.DrawImage($srcA, (New-Object System.Drawing.Rectangle -ArgumentList 0,0,$CW,$CH), (New-Object System.Drawing.Rectangle -ArgumentList $X0,$Y0,$CW,$CH), [System.Drawing.GraphicsUnit]::Pixel)
$gA.Dispose()
$cB = New-Object System.Drawing.Bitmap -ArgumentList $CW,$CH
$gB = [System.Drawing.Graphics]::FromImage($cB)
$gB.DrawImage($srcB, (New-Object System.Drawing.Rectangle -ArgumentList 0,0,$CW,$CH), (New-Object System.Drawing.Rectangle -ArgumentList $X0,$Y0,$CW,$CH), [System.Drawing.GraphicsUnit]::Pixel)
$gB.Dispose()

# build a strip: [A @1x][B @1x][A @2x][B @2x]  and a true 60x48 cameo-size column
$pad = 10
$rowH = 96*2
$Wd = $CW + $pad + $CW + $pad*2 + $CW*2 + $pad + $CW*2 + 4
$Hd = $rowH + 26
$dst = New-Object System.Drawing.Bitmap -ArgumentList $Wd,$Hd
$g = [System.Drawing.Graphics]::FromImage($dst)
$g.Clear([System.Drawing.Color]::FromArgb(255,18,20,24))
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$x = 2
# native 1x
$g.DrawImage($cA,$x,0,$CW,$CH); $x += $CW + $pad
$g.DrawImage($cB,$x,0,$CW,$CH); $x += $CW + $pad*2
# 2x
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.DrawImage($cA,$x,0,$CW*2,$CH*2); $x += $CW*2 + $pad
$g.DrawImage($cB,$x,0,$CW*2,$CH*2)
$g.Dispose()

$fontStyle=[System.Drawing.FontStyle]::Regular
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',([float]11),$fontStyle
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,235,235,235))
$g2=[System.Drawing.Graphics]::FromImage($dst)
$g2.DrawString('original 120x96', $font,$br,[float]2,[float]($rowH+2))
$g2.DrawString('fixed 120x96', $font,$br,[float](2+$CW+$pad),[float]($rowH+2))
$g2.DrawString('original 2x', $font,$br,[float](2+2*($CW+$pad)+$pad),[float]($rowH+2))
$g2.DrawString('fixed 2x', $font,$br,[float](2+2*($CW+$pad)+$pad+$CW*2+$pad),[float]($rowH+2))
$g2.Dispose(); $font.Dispose(); $br.Dispose()
$dst.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
$srcA.Dispose(); $srcB.Dispose(); $cA.Dispose(); $cB.Dispose()
"$Out $((Get-Item $Out).Length) bytes ${Wd}x${Hd}"
