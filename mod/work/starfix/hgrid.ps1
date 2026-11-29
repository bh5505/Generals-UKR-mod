param([string]$Out='C:\Users\libby\Default Project\mod\work\starfix\hgrid.png')
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

$items=@(
 @{L='ORIGINAL (star)'; P="$ROOT\mod\work\starfix\ukr_cb_logo.orig.tga"},
 @{L='h=44'; P="$ROOT\mod\work\starfix\t44\ukr_cb_logo.orig.tga"},
 @{L='h=48'; P="$ROOT\mod\work\starfix\t48\ukr_cb_logo.orig.tga"},
 @{L='h=52'; P="$ROOT\mod\work\starfix\t52\ukr_cb_logo.orig.tga"},
 @{L='h=62'; P="$ROOT\mod\work\starfix\t62\ukr_cb_logo.orig.tga"}
)
$Zoom=4
$pad=8;$labelH=22
$ims=@(); foreach($it in $items){ $ims+=(@{L=$it.L;I=(ReadTga $it.P)}) }
$W=$ims[0].I.W;$H=$ims[0].I.H
$outW=$pad+($W*$Zoom+$pad)*$ims.Count
$outH=$pad+$labelH+$H*$Zoom
$bmp=New-Object System.Drawing.Bitmap $outW,$outH
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,18,18,22))
$font=New-Object System.Drawing.Font('Consolas',9,[System.Drawing.FontStyle]::Bold)
$br=New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255,235,235,215))
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$x=$pad
foreach($e in $ims){
  $img=$e.I
  $tmp=New-Object System.Drawing.Bitmap $img.W,$img.H
  for($y=0;$y -lt $img.H;$y++){for($xx=0;$xx -lt $img.W;$xx++){
    $p=$img.Px[$y*$img.W+$xx]
    $tmp.SetPixel($xx,$y,[System.Drawing.Color]::FromArgb((($p -shr 24)-band 0xFF),(($p -shr 16)-band 0xFF),(($p -shr 8)-band 0xFF),($p -band 0xFF)))}}
  $g.DrawImage($tmp,[float]$x,[float]($pad+$labelH),[float]($img.W*$Zoom),[float]($img.H*$Zoom))
  $g.DrawString($e.L,$font,$br,[float]$x,[float]3)
  $tmp.Dispose()
  $x += $img.W*$Zoom + $pad
}
$g.Dispose(); $bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
Write-Output ("{0}  {1}x{2}  bytes {3}" -f $Out,$outW,$outH,(Get-Item $Out).Length)

