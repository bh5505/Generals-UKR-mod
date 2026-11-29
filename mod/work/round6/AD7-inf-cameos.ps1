# AD7-inf-cameos.ps1 - are the four infantry cameos actually distinct, or did the gate just stop
# grouping them? Show them at their true 60x48 and measure.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$tex = Join-Path $root 'mod\uk\Art\Textures'
$raw = [System.IO.File]::ReadAllBytes((Join-Path $tex 'ukr_ui_cameos.tga'))
$sheetWide = [int]$raw[12] -bor ([int]$raw[13] -shl 8)

$cells = @(
  @{N='SUHijacker'; L=249; T=151 },
  @{N='SURebel';    L=63;  T=201 },
  @{N='SUSaboteur'; L=187; T=201 },
  @{N='SUWorker';   L=249; T=251 }
)
$cw=60; $ch=48
'=== the four infantry cameos, as they actually are ==='
$hashes = @()
foreach ($c in $cells) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $buf = New-Object byte[] ($cw*$ch*3)
  for ($yy=0; $yy -lt $ch; $yy++) {
    $srcRow = 18 + (($c.T+$yy)*$sheetWide*4) + ($c.L*4)
    for ($xx=0; $xx -lt $cw; $xx++) {
      $sp = $srcRow + $xx*4
      $dp = ($yy*$cw+$xx)*3
      $buf[$dp]=$raw[$sp+2]; $buf[$dp+1]=$raw[$sp+1]; $buf[$dp+2]=$raw[$sp]
      [void]$set.Add(([int]$raw[$sp+2] -shl 16) -bor ([int]$raw[$sp+1] -shl 8) -bor [int]$raw[$sp])
    }
  }
  $md5=[System.Security.Cryptography.MD5]::Create()
  $hh=([System.BitConverter]::ToString($md5.ComputeHash($buf)) -replace '-','')
  $hashes += $hh
  '{0,-12} colours={1,5}  hash={2}' -f $c.N, $set.Count, $hh.Substring(0,12)
}
''
'   distinct hashes: {0} of 4' -f ($hashes | Select-Object -Unique).Count

# montage at 3x
$S=3; $gap=8; $labH=11; $cols=4
$mW=$cols*($cw*$S+$gap)+$gap
$mH=($ch*$S+$labH+$gap)+$gap
$canvas=New-Object System.Drawing.Bitmap($mW,$mH)
$g=[System.Drawing.Graphics]::FromImage($canvas)
$g.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font=New-Object System.Drawing.Font('Consolas',7)
$k=0
foreach ($c in $cells) {
  $bm=New-Object System.Drawing.Bitmap($cw,$ch)
  for ($yy=0; $yy -lt $ch; $yy++) {
    $srcRow = 18 + (($c.T+$yy)*$sheetWide*4) + ($c.L*4)
    for ($xx=0; $xx -lt $cw; $xx++) {
      $sp = $srcRow + $xx*4
      $bm.SetPixel($xx,$yy,[System.Drawing.Color]::FromArgb(255,$raw[$sp+2],$raw[$sp+1],$raw[$sp]))
    }
  }
  $cx=$gap+$k*($cw*$S+$gap)
  $g.DrawImage($bm,(New-Object System.Drawing.Rectangle($cx,($gap+$labH),($cw*$S),($ch*$S))),(New-Object System.Drawing.Rectangle(0,0,$cw,$ch)),[System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($gap+$labH-1),($cw*$S+1),($ch*$S+1))
  $g.DrawString($c.N,$font,[System.Drawing.Brushes]::Gainsboro,$cx,$gap)
  $bm.Dispose()
  $k++
}
$g.Dispose()
$out=Join-Path $root 'mod\work\round6\MON13-INF-CAMEOS-x3.png'
$canvas.Save($out,[System.Drawing.Imaging.ImageFormat]::Png); $canvas.Dispose()
"wrote $out"
