# AD7-mont-batch4.ps1 - native montage of batch 4a cells from the shipped sheets.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$tex = Join-Path $root 'mod\uk\Art\Textures'
$sheets = @{}
function GetCell([int]$cl, [int]$ct, [int]$cw, [int]$ch, [string]$sheetName) {
  if (-not $script:sheets.ContainsKey($sheetName)) {
    $raw = [System.IO.File]::ReadAllBytes((Join-Path $tex $sheetName))
    $script:sheets[$sheetName] = @{
      Bytes = $raw
      Wide = [int]$raw[12] -bor ([int]$raw[13] -shl 8)
    }
  }
  $sh = $script:sheets[$sheetName]
  $bm = New-Object System.Drawing.Bitmap($cw, $ch)
  for ($yy = 0; $yy -lt $ch; $yy++) {
    $srcRow = 18 + (($ct+$yy)*$sh.Wide*4) + ($cl*4)
    for ($xx = 0; $xx -lt $cw; $xx++) {
      $sp = $srcRow + $xx*4
      $bm.SetPixel($xx,$yy,[System.Drawing.Color]::FromArgb(255,$sh.Bytes[$sp+2],$sh.Bytes[$sp+1],$sh.Bytes[$sp]))
    }
  }
  return $bm
}

$ports = @(
  @{N='ArmourPlant';    L=745; T=101 },
  @{N='VolunteerCentre';L=1;   T=201 },
  @{N='Barracks';       L=621; T=101 },
  @{N='Himars static';  L=497; T=101 },
  @{N='HimarsMobile';   L=497; T=301 },
  @{N='ControlledMine'; L=373; T=201 },
  @{N='RebuildSite';    L=497; T=401 },
  @{N='AidDepot';       L=869; T=101 },
  @{N='Volunteer';      L=869; T=1   },
  @{N='Mobilisation';   L=1;   T=101 }
)
$cw=120; $ch=96
$S=1
$gap=8; $labH=11; $cols=5
$rows=[int][Math]::Ceiling($ports.Count/$cols)
$mW=$cols*($cw*$S+$gap)+$gap
$mH=$rows*($ch*$S+$labH+$gap)+$gap
$canvas=New-Object System.Drawing.Bitmap($mW,$mH)
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$font=New-Object System.Drawing.Font('Consolas',7)
$k=0
foreach ($c in $ports) {
  $bm = GetCell $c.L $c.T $cw $ch 'ukr_ui_portraits.tga'
  $cx=$gap+($k%$cols)*($cw*$S+$gap)
  $cy=$gap+[int][Math]::Floor($k/$cols)*($ch*$S+$labH+$gap)
  $g.DrawImage($bm,(New-Object System.Drawing.Rectangle($cx,($cy+$labH),($cw*$S),($ch*$S))),(New-Object System.Drawing.Rectangle(0,0,$cw,$ch)),[System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($cy+$labH-1),($cw*$S+1),($ch*$S+1))
  $g.DrawString($c.N,$font,[System.Drawing.Brushes]::Gainsboro,$cx,($cy+1))
  $bm.Dispose()
  $k++
}
$g.Dispose()
$out=Join-Path $root 'mod\work\round6\MON14-BATCH4-PORTRAITS.png'
$canvas.Save($out,[System.Drawing.Imaging.ImageFormat]::Png); $canvas.Dispose()
"wrote $out  ${mW}x${mH}  1:1 at true cell size"

# cameo cell strip at 3x
$cameos = @(
  @{N='SSScudStorm 3 missiles'; L=187; T=101 },
  @{N='SUHeadquarters';         L=187; T=151 },
  @{N='SUPalace';               L=435; T=151 }
)
$S2=3; $cw2=60; $ch2=48
$mW2=3*($cw2*$S2+$gap)+$gap
$mH2=($ch2*$S2+$labH+$gap)+$gap
$canvas2=New-Object System.Drawing.Bitmap($mW2,$mH2)
$g2=[System.Drawing.Graphics]::FromImage($canvas2)
$g2.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$g2.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g2.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$k=0
foreach ($c in $cameos) {
  $bm = GetCell $c.L $c.T $cw2 $ch2 'ukr_ui_cameos.tga'
  $cx=$gap+$k*($cw2*$S2+$gap)
  $g2.DrawImage($bm,(New-Object System.Drawing.Rectangle($cx,($gap+$labH),($cw2*$S2),($ch2*$S2))),(New-Object System.Drawing.Rectangle(0,0,$cw2,$ch2)),[System.Drawing.GraphicsUnit]::Pixel)
  $g2.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($gap+$labH-1),($cw2*$S2+1),($ch2*$S2+1))
  $g2.DrawString($c.N,$font,[System.Drawing.Brushes]::Gainsboro,$cx,$gap)
  $bm.Dispose()
  $k++
}
$g2.Dispose()
$out2=Join-Path $root 'mod\work\round6\MON15-BATCH4-CAMEOS-x3.png'
$canvas2.Save($out2,[System.Drawing.Imaging.ImageFormat]::Png); $canvas2.Dispose()
"wrote $out2  ${mW2}x${mH2}"
