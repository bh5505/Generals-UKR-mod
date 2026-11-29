param([string]$Out = 'C:\Users\libby\Default Project\mod\work\starfix\sweep.png')
$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

$items = @(
  @{L='BEFORE (star)';   P="$ROOT\mod\work\starfix\ukr_cb_logo.orig.tga"},
  @{L='rim 0.10';        P="$ROOT\mod\work\starfix\rs10\ukr_cb_logo.orig.tga"},
  @{L='rim 0.18';        P="$ROOT\mod\work\starfix\rs18\ukr_cb_logo.orig.tga"},
  @{L='rim 0.30';        P="$ROOT\mod\work\starfix\rs30\ukr_cb_logo.orig.tga"}
)
$Zoom=3
$pad=10; $labelH=24
$ims = @()
foreach($it in $items){ $ims += @{ L=$it.L; I=(ReadTga $it.P) } }
$W=$ims[0].I.W; $H=$ims[0].I.H
$outW = $pad + ($W*$Zoom + $pad)*$ims.Count
$outH = $pad + $labelH + $H*$Zoom
$bmp = New-Object System.Drawing.Bitmap $outW,$outH
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,20,20,24))
$font = New-Object System.Drawing.Font('Consolas',10,[System.Drawing.FontStyle]::Bold)
$br = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255,230,230,210))
$x=$pad
foreach($e in $ims){
  $img=$e.I
  $tmp=New-Object System.Drawing.Bitmap $img.W,$img.H
  for($y=0;$y -lt $img.H;$y++){for($xx=0;$xx -lt $img.W;$xx++){
    $p=$img.Px[$y*$img.W+$xx]
    $tmp.SetPixel($xx,$y,[System.Drawing.Color]::FromArgb((($p -shr 24)-band 0xFF),(($p -shr 16)-band 0xFF),(($p -shr 8)-band 0xFF),($p -band 0xFF)))
  }}
  $g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $g.DrawImage($tmp,[float]$x,[float]($pad+$labelH),[float]($img.W*$Zoom),[float]($img.H*$Zoom))
  $g.DrawString($e.L,$font,$br,[float]$x,[float]4)
  $tmp.Dispose()
  $x += $img.W*$Zoom + $pad
}
$g.Dispose()
$bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Output ("wrote $Out  bytes {(Get-Item $Out).Length}")
Write-Output ("size {0}x{1}" -f $outW,$outH)
Write-Output ("bytes: {0}" -f (Get-Item $Out).Length)
