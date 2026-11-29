param(
  [string]$FileA='', [string]$FileB='', [string]$OutPath='',
  [int]$PanelW=400, [int]$PanelH=300, [string]$LabelA='BEFORE', [string]$LabelB='AFTER'
)
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

# PS 5.1: variable names are CASE-INSENSITIVE. $outW and $OutW are THE SAME
# variable - which silently corrupted the first version of this montage.
# Every name below is deliberately distinct.

$imgA = ReadTga $FileA
$imgB = ReadTga $FileB

function Down($img,[int]$targetW,[int]$targetH){
  $bm=New-Object System.Drawing.Bitmap $targetW,$targetH
  $sx=$img.W/[double]$targetW; $sy=$img.H/[double]$targetH
  for($y=0;$y -lt $targetH;$y++){
    for($x=0;$x -lt $targetW;$x++){
      $x0=[int][math]::Floor($x*$sx); $x1=[int][math]::Ceiling(($x+1)*$sx)
      $y0=[int][math]::Floor($y*$sy); $y1=[int][math]::Ceiling(($y+1)*$sy)
      if($x1 -le $x0){$x1=$x0+1}; if($y1 -le $y0){$y1=$y0+1}
      $rr=0;$gg=0;$bb=0;$aa=0;$nn=0
      for($yy=$y0;$yy -lt $y1 -and $yy -lt $img.H;$yy++){
        for($xx=$x0;$xx -lt $x1 -and $xx -lt $img.W;$xx++){
          $p=$img.Px[$yy*$img.W+$xx]
          $aa+=(($p -shr 24)-band 0xFF); $rr+=(($p -shr 16)-band 0xFF)
          $gg+=(($p -shr 8)-band 0xFF); $bb+=($p -band 0xFF); $nn++
        }
      }
      if($nn -gt 0){ $bm.SetPixel($x,$y,[System.Drawing.Color]::FromArgb([int]($aa/$nn),[int]($rr/$nn),[int]($gg/$nn),[int]($bb/$nn))) }
    }
  }
  return $bm
}

$bmpA = Down $imgA $PanelW $PanelH
$bmpB = Down $imgB $PanelW $PanelH

$padPx=12; $labH=22
$totalW = $padPx*3 + $PanelW*2
$totalH = $padPx*2 + $labH + $PanelH
$canvas = New-Object System.Drawing.Bitmap $totalW,$totalH
$gc=[System.Drawing.Graphics]::FromImage($canvas)
$gc.Clear([System.Drawing.Color]::FromArgb(255,16,16,20))
$gc.DrawImage($bmpA,$padPx,($padPx+$labH))
$gc.DrawImage($bmpB,($padPx*2+$PanelW),($padPx+$labH))
$fontObj=New-Object System.Drawing.Font('Consolas',10,[System.Drawing.FontStyle]::Bold)
$brushObj=New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255,235,235,215))
$gc.DrawString($LabelA,$fontObj,$brushObj,[float]$padPx,[float]4)
$gc.DrawString($LabelB,$fontObj,$brushObj,[float]($padPx*2+$PanelW),[float]4)
$gc.Dispose()
$canvas.Save($OutPath,[System.Drawing.Imaging.ImageFormat]::Png)
$bmpA.Dispose(); $bmpB.Dispose(); $canvas.Dispose()

Write-Output ("wrote {0}" -f $OutPath)
Write-Output ("  canvas {0}x{1}, each panel {2}x{3}" -f $totalW,$totalH,$PanelW,$PanelH)
Write-Output ("  bytes {0}" -f (Get-Item $OutPath).Length)
