# AD7-sci-installed.ps1 - 1:1 and 4x montage of the nine cells READ BACK FROM THE SHIPPED SHEET.
# Not from the sources. This is what the game will sample.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$sheetPath = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'

$b=[System.IO.File]::ReadAllBytes($sheetPath)
$w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
$div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18

function CellBmp($Left,$TopP,$Right,$Bot){
  $cw=$Right-$Left; $ch=$Bot-$TopP
  $bmp=New-Object System.Drawing.Bitmap($cw,$ch)
  for($y=0;$y -lt $ch;$y++){
    $yy=$TopP+$y
    $sy= if($top){$yy}else{$h-1-$yy}
    for($x=0;$x -lt $cw;$x++){
      $i=$off+(($sy*$w)+($Left+$x))*$div
      $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$b[$i+2],$b[$i+1],$b[$i]))
    }
  }
  return $bmp
}

$cells = @(
  @('FPV',311,151,371,199), @('salvage',311,101,371,149), @('fibre',63,151,123,199),
  @('ammo',373,101,433,149), @('armour',435,101,495,149), @('counterbat',1,151,61,199),
  @('repair',435,51,495,99), @('MiG',125,151,185,199), @('recon',249,151,309,199)
)

$cw=60; $ch=48
$font=New-Object System.Drawing.Font('Consolas',7)
$brush=[System.Drawing.Brushes]::Gainsboro
$gap=8; $labH=11

# ---- 1:1 ----
$cols=3; $rows=3
$W=$cols*($cw+$gap)+$gap; $H=$rows*($ch+$labH+$gap)+$gap
$A=New-Object System.Drawing.Bitmap($W,$H)
$ga=[System.Drawing.Graphics]::FromImage($A)
$ga.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$ga.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$k=0; $bmps=@()
foreach($c in $cells){
  $cb = CellBmp $c[1] $c[2] $c[3] $c[4]
  $bmps += ,$cb
  $cx=$gap+($k%$cols)*($cw+$gap)
  $cy=$gap+[int][Math]::Floor($k/$cols)*($ch+$labH+$gap)
  $rect=New-Object System.Drawing.Rectangle(0,0,$cw,$ch)
  $ga.DrawImage($cb,(New-Object System.Drawing.Rectangle($cx,($cy+$labH),$cw,$ch)),$rect,[System.Drawing.GraphicsUnit]::Pixel)
  $ga.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($cy+$labH-1),($cw+1),($ch+1))
  $ga.DrawString($c[0],$font,$brush,$cx,($cy+1))
  $k++
}
$ga.Dispose()
$pA=Join-Path $root 'mod\work\round6\MON8-SCI-INSTALLED-60x48.png'
$A.Save($pA,[System.Drawing.Imaging.ImageFormat]::Png); $A.Dispose()
"wrote $pA"

# ---- 4x ----
$S=4
$W2=$cols*($cw*$S+$gap)+$gap; $H2=$rows*($ch*$S+$labH+$gap)+$gap
$B2=New-Object System.Drawing.Bitmap($W2,$H2)
$gb=[System.Drawing.Graphics]::FromImage($B2)
$gb.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$gb.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gb.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$k=0
foreach($cb in $bmps){
  $cx=$gap+($k%$cols)*($cw*$S+$gap)
  $cy=$gap+[int][Math]::Floor($k/$cols)*($ch*$S+$labH+$gap)
  $rect=New-Object System.Drawing.Rectangle(0,0,$cw,$ch)
  $gb.DrawImage($cb,(New-Object System.Drawing.Rectangle($cx,($cy+$labH),($cw*$S),($ch*$S))),$rect,[System.Drawing.GraphicsUnit]::Pixel)
  $gb.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($cy+$labH-1),($cw*$S+1),($ch*$S+1))
  $gb.DrawString($cells[$k][0],$font,$brush,$cx,($cy+1))
  $k++
}
$gb.Dispose()
$pB=Join-Path $root 'mod\work\round6\MON9-SCI-INSTALLED-x4.png'
$B2.Save($pB,[System.Drawing.Imaging.ImageFormat]::Png); $B2.Dispose()
"wrote $pB"

# corner level of each installed cell, to prove the charcoal match survived the resample
''
'=== installed cell corner luminance (vehicle cameos measured 0.6..17.1, mean 7.9) ==='
foreach($c in $cells){
  $cb = CellBmp $c[1] $c[2] $c[3] $c[4]
  $xs=@(0,($cw-6),0,($cw-6)); $ys=@(0,0,($ch-6),($ch-6))
  $tot=0.0
  for($q=0;$q -lt 4;$q++){
    $s=0.0;$n=0
    for($y=$ys[$q];$y -lt ($ys[$q]+6);$y++){ for($x=$xs[$q];$x -lt ($xs[$q]+6);$x++){
      $px=$cb.GetPixel($x,$y)
      $s += 0.2126*$px.R+0.7152*$px.G+0.0722*$px.B; $n++ } }
    $tot += $s/$n
  }
  '{0,-12} cornerL = {1,6:N1}' -f $c[0], ($tot/4.0)
  $cb.Dispose()
}
foreach($cb in $bmps){ $cb.Dispose() }
