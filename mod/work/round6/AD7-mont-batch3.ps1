# AD7-mont-batch3.ps1 - native montage of batch 3, read back from the shipped sheets.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$tex = Join-Path $root 'mod\uk\Art\Textures'

$sheets = @{}
function GetSheet([string]$n) {
  if (-not $script:sheets.ContainsKey($n)) {
    $raw = [System.IO.File]::ReadAllBytes((Join-Path $tex $n))
    $script:sheets[$n] = @{
      Bytes = $raw
      Wide = [int]$raw[12] -bor ([int]$raw[13] -shl 8)
    }
  }
  return $script:sheets[$n]
}
function GetCell([int]$cl, [int]$ct, [int]$cw, [int]$ch, [string]$sheetName) {
  $sh = GetSheet $sheetName
  $bm = New-Object System.Drawing.Bitmap($cw, $ch)
  for ($yy=0; $yy -lt $ch; $yy++) {
    $srcRow = 18 + (($ct+$yy)*$sh.Wide*4) + ($cl*4)
    for ($xx=0; $xx -lt $cw; $xx++) {
      $sp = $srcRow + $xx*4
      $bm.SetPixel($xx,$yy,[System.Drawing.Color]::FromArgb(255,$sh.Bytes[$sp+2],$sh.Bytes[$sp+1],$sh.Bytes[$sp]))
    }
  }
  return $bm
}

# ---- row A: the 7 cameo cells at 60x48, 3x nearest ----
$cameos = @(
  @{N='SAArtillery'; L=63;  T=1;   R=123; B=49 },
  @{N='SUScudLauncher'; L=311; T=201; R=371; B=249 },
  @{N='SUScudStorm'; L=373; T=201; R=433; B=249 },
  @{N='SABattleDrone'; L=125; T=1;   R=185; B=49 },
  @{N='SAScout'; L=249; T=1;   R=309; B=49 },
  @{N='SASpGunship'; L=311; T=1;   R=371; B=49 },
  @{N='SUGPS01 relay'; L=125; T=151; R=185; B=199 }
)
$S = 3
$cw = 60; $ch = 48
$gap = 8; $labH = 11; $cols = 4
$rowsA = 2
$mW = $cols*($cw*$S+$gap)+$gap
$mH = $rowsA*($ch*$S+$labH+$gap)+$gap
$canvasA = New-Object System.Drawing.Bitmap($mW,$mH)
$ga = [System.Drawing.Graphics]::FromImage($canvasA)
$ga.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$ga.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$ga.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas',7)
$k = 0
foreach ($c in $cameos) {
  $bm = GetCell $c.L $c.T $cw $ch 'ukr_ui_cameos.tga'
  $cx = $gap + ($k % $cols)*($cw*$S+$gap)
  $cy = $gap + [int][Math]::Floor($k / $cols)*($ch*$S+$labH+$gap)
  $ga.DrawImage($bm, (New-Object System.Drawing.Rectangle($cx,($cy+$labH),($cw*$S),($ch*$S))), (New-Object System.Drawing.Rectangle(0,0,$cw,$ch)), [System.Drawing.GraphicsUnit]::Pixel)
  $ga.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($cy+$labH-1),($cw*$S+1),($ch*$S+1))
  $ga.DrawString($c.N,$font,[System.Drawing.Brushes]::Gainsboro,$cx,($cy+1))
  $bm.Dispose()
  $k++
}
$ga.Dispose()
$outA = Join-Path $root 'mod\work\round6\MON11-BATCH3-CAMEOS-x3.png'
$canvasA.Save($outA,[System.Drawing.Imaging.ImageFormat]::Png); $canvasA.Dispose()
"wrote $outA  ${mW}x${mH}"

# ---- row B: the 3 drone portraits at 120x96, 2x ----
$ports = @(
  @{N='Bober';        L=125; T=401; R=245; B=497 },
  @{N='ReconDrone';   L=249; T=401; R=369; B=497 },
  @{N='Liutyi';       L=373; T=401; R=493; B=497 }
)
$S2 = 2
$pw = 120; $ph = 96
$mW2 = 3*($pw*$S2+$gap)+$gap
$mH2 = ($ph*$S2+$labH+$gap)+$gap
$canvasB = New-Object System.Drawing.Bitmap($mW2,$mH2)
$gb = [System.Drawing.Graphics]::FromImage($canvasB)
$gb.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$gb.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gb.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$k = 0
foreach ($c in $ports) {
  $bm = GetCell $c.L $c.T $pw $ph 'ukr_ui_portraits.tga'
  $cx = $gap + $k*($pw*$S2+$gap)
  $gb.DrawImage($bm, (New-Object System.Drawing.Rectangle($cx,($gap+$labH),($pw*$S2),($ph*$S2))), (New-Object System.Drawing.Rectangle(0,0,$pw,$ph)), [System.Drawing.GraphicsUnit]::Pixel)
  $gb.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($gap+$labH-1),($pw*$S2+1),($ph*$S2+1))
  $gb.DrawString($c.N,$font,[System.Drawing.Brushes]::Gainsboro,$cx,$gap)
  $bm.Dispose()
  $k++
}
$gb.Dispose()
$outB = Join-Path $root 'mod\work\round6\MON12-BATCH3-DRONES-x2.png'
$canvasB.Save($outB,[System.Drawing.Imaging.ImageFormat]::Png); $canvasB.Dispose()
"wrote $outB  ${mW2}x${mH2}"
