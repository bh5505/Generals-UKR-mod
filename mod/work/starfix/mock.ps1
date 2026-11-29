param(
  [string]$A='', [string]$B='', [string]$Out='',
  [int]$OutW=400, [int]$OutH=300, [string]$LabelA='BEFORE', [string]$LabelB='AFTER'
)
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
Add-Type -AssemblyName System.Drawing

$ia = ReadTga $A
$ib = ReadTga $B
# box-downscale each to OutW x OutH (area average) - this is what the GPU does
function Down($img,[int]$ow,[int]$oh){
  $bmp=New-Object System.Drawing.Bitmap $ow,$oh
  $sx=$img.W/[double]$ow; $sy=$img.H/[double]$oh
  for($y=0;$y -lt $oh;$y++){
    for($x=0;$x -lt $ow;$x++){
      $x0=[int][math]::Floor($x*$sx); $x1=[int][math]::Ceiling(($x+1)*$sx)
      $y0=[int][math]::Floor($y*$sy); $y1=[int][math]::Ceiling(($y+1)*$sy)
      if($x1 -le $x0){$x1=$x0+1}; if($y1 -le $y0){$y1=$y0+1}
      $r=0;$g=0;$b=0;$a=0;$n=0
      for($yy=$y0;$yy -lt $y1 -and $yy -lt $img.H;$yy++){
        for($xx=$x0;$xx -lt $x1 -and $xx -lt $img.W;$xx++){
          $p=$img.Px[$yy*$img.W+$xx]
          $a+=(($p -shr 24)-band 0xFF); $r+=(($p -shr 16)-band 0xFF)
          $g+=(($p -shr 8)-band 0xFF); $b+=($p -band 0xFF); $n++
        }
      }
      if($n -gt 0){ $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb([int]($a/$n),[int]($r/$n),[int]($g/$n),[int]($b/$n))) }
    }
  }
  return $bmp
}
$ba = Down $ia $OutW $OutH
$bb = Down $ib $OutW $OutH

$pad=12; $labelH=22
$outW=$pad*3+$OutW*2
$outH=$pad*2+$labelH+$OutH
$c=New-Object System.Drawing.Bitmap $outW,$outH
$g2=[System.Drawing.Graphics]::FromImage($c)
$g2.Clear([System.Drawing.Color]::FromArgb(255,16,16,20))
$g2.DrawImage($ba,$pad,($pad+$labelH))
$g2.DrawImage($bb,($pad*2+$OutW),($pad+$labelH))
$f=New-Object System.Drawing.Font('Consolas',10,[System.Drawing.FontStyle]::Bold)
$br=New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255,235,235,215))
$g2.DrawString($LabelA,$f,$br,[float]$pad,[float]4)
$g2.DrawString($LabelB,$f,$br,[float]($pad*2+$OutW),[float]4)
$g2.Dispose()
$c.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$ba.Dispose(); $bb.Dispose(); $c.Dispose()
Write-Output ("$Out  ${outW}x${outH}  each panel ${OutW}x${OutH}  bytes $((Get-Item $Out).Length)")
