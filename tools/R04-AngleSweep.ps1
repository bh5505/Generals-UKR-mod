# R04-AngleSweep.ps1 - render one model across azimuth x elevation at NATIVE 60x48 and lay it
# out as a labelled grid. Used to PICK a camera angle by looking, not by guessing.
param(
  [string]$Model = 'UKRY1HIMARS.w3d',
  [string]$Tag = 'himars',
  [string]$Hide = '',
  [string]$Pose = '',
  [string]$Skel = '',
  [string]$OutDir = 'mod\work\ui\render\r04sweep',
  [int]$Bands = 4,
  [double]$Fill = 0.92,
  [double]$Focal = 9.0,
  [double]$AzFrom = 145, [double]$AzTo = 335, [double]$AzStep = 30,
  [string]$Els = '14,24,34'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skp = ''
if ($Skel) { $skp = Join-Path 'mod\work\ui\render\skel' $Skel }

function SavePng([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra = New-Object byte[] ($w*$h*4)
  for ($i = 0; $i -lt ($w*$h*4); $i += 4) { $bgra[$i]=$px[$i+2]; $bgra[$i+1]=$px[$i+1]; $bgra[$i+2]=$px[$i]; $bgra[$i+3]=255 }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w*$h*4)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

$azs = @()
for ($a = $AzFrom; $a -le $AzTo; $a += $AzStep) { $azs += $a }
$ell = @($Els -split ',' | ForEach-Object { [double]$_ })
$RW = 480; $RH = 384
$S = 4; $cw = 60*$S + 6; $chh = 48*$S + 20
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw*$azs.Count + 8), ($chh*$ell.Count + 8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 14,15,18))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 220,220,225))
for ($ei = 0; $ei -lt $ell.Count; $ei++) {
  for ($ai = 0; $ai -lt $azs.Count; $ai++) {
    $az = [double]$azs[$ai]; $el = [double]$ell[$ei]
    $r = Invoke-W3DRender -Model (Join-Path $w3d $Model) -TexDir $tex -Skeleton $skp -Hide $Hide -Pose $Pose `
          -W $RW -H $RH -Az $az -El $el -Fill $Fill -Horizon 0.55 `
          -Amb 0.52 -Key 0.62 -FillL 0.22 -Cap 255 -Sharpen 0.0 -Outline 1 `
          -Scene dusk -Rim 0.55 -SceneSeed 3.7 -Focal $Focal -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
          -Bands $Bands -UpBias 0.55 -SpecK 0.35
    $p240 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, $RW, $RH)
    $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)
    $p = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
    $cx = $ai*$cw + 4; $cy = $ei*$chh + 4
    $g.DrawString(('az{0}/el{1}' -f $az, $el), $font, $br, $cx, $cy)
    for ($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 60;$x++){
      $o = ($y*60+$x)*4
      $c = [System.Drawing.Color]::FromArgb(255, $p[$o], $p[$o+1], $p[$o+2])
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $c), ($cx+$x*$S), ($cy+16+$y*$S), $S, $S)
    } }
  }
}
$g.Dispose()
$out = Join-Path $OutDir ($Tag + '_sweep.png')
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$cp = Join-Path 'FOR REVIEW' ('r04-sweep-' + $Tag + '.png')
Copy-Item $out $cp -Force
$kb = [int]((Get-Item $cp).Length/1024)
Write-Host ('sweep -> ' + $cp + ' (' + $kb + ' KB)  ' + $azs.Count + ' az x ' + $ell.Count + ' el')
