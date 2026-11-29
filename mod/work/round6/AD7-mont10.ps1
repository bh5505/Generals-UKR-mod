Add-Type -AssemblyName System.Drawing
$root='C:\Users\libby\Default Project'
$p=Join-Path $root 'mod\uk\Art\Textures\ukr_ui_portraits.tga'
$raw=[System.IO.File]::ReadAllBytes($p)
$sheetWide=[int]$raw[12] -bor ([int]$raw[13] -shl 8)
$sheetHigh=[int]$raw[14] -bor ([int]$raw[15] -shl 8)
$base=18
$cells=@(
 @('Saper',125,1),@('Strilets',249,1),@('Diversant',621,1),@('TrophyTeam',745,1)
)
$cellW=120; $cellH=96
$font=New-Object System.Drawing.Font('Consolas',8)
$gap=8; $labH=12; $cols=2
$mW=$cols*($cellW+$gap)+$gap
$mH=2*($cellH+$labH+$gap)+$gap
$canvas=New-Object System.Drawing.Bitmap($mW,$mH)
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$k=0
foreach($c in $cells){
  $bm=New-Object System.Drawing.Bitmap($cellW,$cellH)
  for($yy=0;$yy -lt $cellH;$yy++){
    $srcRow=$base+(($c[2]+$yy)*$sheetWide*4)+($c[1]*4)
    for($xx=0;$xx -lt $cellW;$xx++){
      $sp=$srcRow+$xx*4
      $bm.SetPixel($xx,$yy,[System.Drawing.Color]::FromArgb(255,$raw[$sp+2],$raw[$sp+1],$raw[$sp]))
    }
  }
  $cx=$gap+($k%$cols)*($cellW+$gap)
  $cy=$gap+[int][Math]::Floor($k/$cols)*($cellH+$labH+$gap)
  $g.DrawImage($bm,(New-Object System.Drawing.Rectangle($cx,($cy+$labH),$cellW,$cellH)))
  $g.DrawString($c[0],$font,[System.Drawing.Brushes]::Gainsboro,$cx,($cy+1))
  $bm.Dispose()
  $k++
}
$g.Dispose()
$out=Join-Path $root 'mod\work\round6\MON10-INFANTRY-INSTALLED.png'
$canvas.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$canvas.Dispose()
"wrote $out ${mW}x${mH}"
