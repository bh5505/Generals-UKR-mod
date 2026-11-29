Add-Type -AssemblyName System.Drawing
$root='C:\Users\libby\Default Project'
$tex=Join-Path $root 'mod\uk\Art\Textures'
function GetCell($cl,$ct,$cw,$ch,$name){
  $raw=[System.IO.File]::ReadAllBytes((Join-Path $tex $name))
  $sw=[int]$raw[12] -bor ([int]$raw[13] -shl 8)
  $bm=New-Object System.Drawing.Bitmap($cw,$ch)
  for($yy=0;$yy -lt $ch;$yy++){
    $srcRow=18+(($ct+$yy)*$sw*4)+($cl*4)
    for($xx=0;$xx -lt $cw;$xx++){
      $sp=$srcRow+$xx*4
      $bm.SetPixel($xx,$yy,[System.Drawing.Color]::FromArgb(255,$raw[$sp+2],$raw[$sp+1],$raw[$sp]))
    }
  }
  return $bm
}
$cells=@(
 @{N='MigArmor'; F='ukr_ui_cameos.tga'; L=1; T=101; W=60; H=48},
 @{N='sci_repair'; F='ukr_ui_sci60.tga'; L=63; T=1; W=60; H=48},
 @{N='act_repair'; F='ukr_ui_sci60.tga'; L=187; T=151; W=60; H=48}
)
$S=3; $gap=8; $labH=11
$cw=60; $ch=48
$mW=3*($cw*$S+$gap)+$gap
$mH=($ch*$S+$labH+$gap)+$gap
$canvas=New-Object System.Drawing.Bitmap($mW,$mH)
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font=New-Object System.Drawing.Font('Consolas',7)
$k=0
foreach($c in $cells){
  $bm=GetCell $c.L $c.T $c.W $c.H $c.F
  $cx=$gap+$k*($cw*$S+$gap)
  $g.DrawImage($bm,(New-Object System.Drawing.Rectangle($cx,($gap+$labH),($cw*$S),($ch*$S))),(New-Object System.Drawing.Rectangle(0,0,$cw,$ch)),[System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($gap+$labH-1),($cw*$S+1),($ch*$S+1))
  $g.DrawString($c.N,$font,[System.Drawing.Brushes]::Gainsboro,$cx,$gap)
  $bm.Dispose()
  $k++
}
$g.Dispose()
$out=Join-Path $root 'mod\work\round6\MON16-BATCH4B-x3.png'
$canvas.Save($out,[System.Drawing.Imaging.ImageFormat]::Png); $canvas.Dispose()
"wrote $out ${mW}x${mH}"
