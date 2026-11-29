# R04-HiRes.ps1 - render ONE subject large, to establish whether a model has the geometry to read
# at icon size at all. Honest answer source: if it is a blob at 480x384 it will never be a cameo.
param(
  [string]$Model = 'UKRC3LIUTYI.w3d',
  [string]$Out = 'FOR REVIEW\r04-TEST-hires-gunship.png',
  [double]$Az = 210, [double]$El = 30, [string]$Hide = '', [string]$Pose = '', [string]$Piv = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
$r = Invoke-W3DRender -Model ('mod\uk\Art\W3D\' + $Model) -TexDir 'mod\uk\Art\Textures' `
      -Hide $Hide -Pose $Pose -PivotRot $Piv -W 640 -H 512 -Az $Az -El $El -Fill 0.94 -Horizon 0.55 `
      -Amb 0.72 -Key 0.90 -FillL 0.40 -Cap 255 -Sharpen 0.6 -Outline 1 -Scene dusk -Rim 0.62 `
      -SceneSeed 3.7 -Focal 8.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 -Bands 4 -UpBias 0.55 -SpecK 0.50 -Desat 0.20 -BaseVal 150
$bmp = New-Object System.Drawing.Bitmap -ArgumentList 640, 512
$rect = New-Object System.Drawing.Rectangle -ArgumentList 0,0,640,512
$bd = $bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$bgra = New-Object byte[] (640*512*4)
for($i=0;$i -lt (640*512*4);$i+=4){$bgra[$i]=$r.Px[$i+2];$bgra[$i+1]=$r.Px[$i+1];$bgra[$i+2]=$r.Px[$i];$bgra[$i+3]=255}
[System.Runtime.InteropServices.Marshal]::Copy($bgra,0,$bd.Scan0,640*512*4)
$bmp.UnlockBits($bd)
$bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $Out).Length/1024); $bmp.Dispose()
Write-Host ('hires -> ' + $Out + ' (' + $kb + ' KB) faces=' + $r.Faces)
