# R04-LauncherSweep.ps1 - the HIMARS/S8 launcher raised: sweep the pivot rotation so the vehicle
# reads as a rocket launcher instead of a flatbed. Judged at native 60x48.
param(
  [string]$Model = 'UKRY1HIMARS.w3d',
  [string]$PivotName = 'Y1TURRETEL',
  [string]$Axis = 'x',
  [string]$OutDir = 'mod\work\ui\render\r04launch',
  [string]$Tag = 'himars_raised',
  [double]$Az = 208, [double]$El = 22
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$RW = 480; $RH = 384
$S = 4; $cw = 60*$S + 6; $chh = 48*$S + 20
$degs = @(-20, 0, 20, 35, 50, 65)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw*$degs.Count + 8), ($chh*2 + 8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,14,15,18))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,220,220,225))
$ei = 0
foreach ($el in @(14, 26)) {
  $ai = 0
  foreach ($d in $degs) {
    $pr = ''
    if ($d -ne 0) { $pr = ('{0}={1},{2}' -f $PivotName, $Axis, $d) }
    $r = Invoke-W3DRender -Model (Join-Path $w3d $Model) -TexDir $tex `
          -W $RW -H $RH -Az $Az -El $el -Fill 0.92 -Horizon 0.55 `
          -Amb 0.52 -Key 0.62 -FillL 0.22 -Cap 255 -Sharpen 0.0 -Outline 1 `
          -Scene dusk -Rim 0.55 -SceneSeed 3.7 -Focal 9.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
          -Bands 4 -UpBias 0.55 -SpecK 0.35 -PivotRot $pr
    $p240 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, $RW, $RH)
    $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)
    $p = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
    $cx = $ai*$cw + 4; $cy = $ei*$chh + 4
    $g.DrawString(('rot{0}/el{1}' -f $d, $el), $font, $br, $cx, $cy)
    if ($r.Notes -match 'pivot-not-found') { $g.DrawString('NOT FOUND', $font, $br, $cx, $cy+10) }
    for ($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 60;$x++){
      $o = ($y*60+$x)*4
      $c = [System.Drawing.Color]::FromArgb(255, $p[$o], $p[$o+1], $p[$o+2])
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $c), ($cx+$x*$S), ($cy+16+$y*$S), $S, $S) } }
    $ai++
  }
  $ei++
}
$g.Dispose()
$out = Join-Path 'FOR REVIEW' ('r04-launcher-' + $Tag + '.png')
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$kb = [int]((Get-Item $out).Length/1024)
$bmp.Dispose()
Write-Host ('launcher sweep -> ' + $out + ' (' + $kb + ' KB)')
