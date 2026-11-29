# R04-TruckProfile.ps1 - a truck reads as a truck in PROFILE (side) or 3/4-front, not from above.
# Sweep the true profile and near-profile angles for the HIMARS chassis at native 60x48.
param([string]$OutDir = 'mod\work\ui\render\r04prof')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$RW=480;$RH=384
$SC=4; $cw=60*$SC+6; $chh=48*$SC+20
$tries = @(
  @{ az=270; el=10; rot=62 }, @{ az=270; el=10; rot=0 },
  @{ az=252; el=14; rot=62 }, @{ az=288; el=14; rot=62 },
  @{ az=270; el=20; rot=62 }, @{ az=270; el=6;  rot=62 },
  @{ az=310; el=16; rot=62 }, @{ az=230; el=16; rot=62 }
)
$bmp=New-Object System.Drawing.Bitmap -ArgumentList ($cw*4+8), ($chh*2+8)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,13,16))
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',9
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,225,230))
for($i=0;$i -lt $tries.Count;$i++){
  $t=$tries[$i]
  $pr = 'TURRETEL=x,' + $t.rot
  $r = Invoke-W3DRender -Model 'mod\uk\Art\W3D\UKRY1HIMARS.w3d' -TexDir 'mod\uk\Art\Textures' -PivotRot $pr `
        -W $RW -H $RH -Az ([double]$t.az) -El ([double]$t.el) -Fill 0.94 -Horizon 0.55 `
        -Amb 0.62 -Key 0.88 -FillL 0.34 -Cap 255 -Sharpen 0.0 -Outline 1 -Scene dusk -Rim 0.62 `
        -SceneSeed 3.7 -Focal 8.5 -Smooth 1 -BgTone 1 -GroundBlur 0.65 -Bands 4 -UpBias 0.55 `
        -SpecK 0.42 -Desat 0.45 -BaseVal 126
  $p240=[W3DRenderLib.Renderer]::Downsample2x($r.Px,$RW,$RH)
  $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
  $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
  $cx=($i%4)*$cw+4; $cy=[int]([Math]::Floor($i/4))*$chh+4
  $g.DrawString(('az{0}/el{1}/rot{2}' -f $t.az,$t.el,$t.rot), $font, $br, $cx, $cy)
  for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
    $o=($y*60+$x)*4
    $cc=[System.Drawing.Color]::FromArgb(255,$p[$o],$p[$o+1],$p[$o+2])
    $bxr=$cx+($x*$SC); $byr=$cy+16+($y*$SC)
    $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $cc), $bxr, $byr, $SC, $SC)}}
}
$g.Dispose()
$out=Join-Path 'FOR REVIEW' 'r04-truck-profile.png'
$bmp.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $out).Length/1024); $bmp.Dispose()
Write-Host ('truck profile sweep -> ' + $out + ' (' + $kb + ' KB)')
