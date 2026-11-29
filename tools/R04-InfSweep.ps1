# R04-InfSweep.ps1 - find the right banded value settings for a thin figure: bands 3/4/5 x base
# 126/150/175, rendered at native 60x48. The figure must show lit/mid/shadow, not one slab.
param([string]$OutDir = 'mod\work\ui\render\r04inf')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$RW=480;$RH=384
$SC=4; $cw=60*$SC+6; $chh=48*$SC+20
$subs = @(
  @{ n='rebel'; m='UKRI1REBEL.w3d'; pose='UIRGRD_ATA'; az=214; skel=''; hide='' },
  @{ n='saboteur'; m='UKRI6SAB.w3d'; pose='UIWRKR_RNA'; az=244; skel=''; hide='' },
  @{ n='worker'; m='UKRW1WORKER.w3d'; pose=''; az=198; skel='UIWRKR_SKL.W3D'; hide='BOX MINED_SKIN' }
)
$cfgs = @(
  @{ t='b4_base126'; nb=4; bv=126; amb=0.86 },
  @{ t='b4_base160'; nb=4; bv=160; amb=0.86 },
  @{ t='b4_base195'; nb=4; bv=195; amb=0.86 },
  @{ t='b3_base195'; nb=3; bv=195; amb=0.86 },
  @{ t='b5_base195'; nb=5; bv=195; amb=0.86 },
  @{ t='b4_base175_a70'; nb=4; bv=175; amb=0.70 }
)
$bmp=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$cfgs.Count+8), ($chh*$subs.Count+8)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,13,16))
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',8
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,225,230))
for($si=0;$si -lt $subs.Count;$si++){
  $s=$subs[$si]
  for($ci=0;$ci -lt $cfgs.Count;$ci++){
    $c=$cfgs[$ci]
    $skp=''; if($s.skel){ $skp=Join-Path 'mod\work\ui\render\skel' $s.skel }
    $r = Invoke-W3DRender -Model ('mod\uk\Art\W3D\'+$s.m) -TexDir 'mod\uk\Art\Textures' -Skeleton $skp -Hide $s.hide -Pose $s.pose `
          -W $RW -H $RH -Az ([double]$s.az) -El 8 -Fill 0.96 -Horizon 0.55 `
          -Amb ([double]$c.amb) -Key 0.80 -FillL 0.44 -Cap 255 -Sharpen 0.0 -Outline 1 `
          -Scene dusk -Rim 0.42 -SceneSeed 3.7 -Focal 9.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
          -Bands ([int]$c.nb) -UpBias 0.55 -SpecK 0.22 -Desat 0.30 -BaseVal ([double]$c.bv)
    $p240=[W3DRenderLib.Renderer]::Downsample2x($r.Px,$RW,$RH)
    $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
    $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
    $cx=$ci*$cw+4; $cy=$si*$chh+4
    $g.DrawString(($s.n+' '+$c.t), $font, $br, $cx, $cy)
    for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
      $o=($y*60+$x)*4
      $cc=[System.Drawing.Color]::FromArgb(255,$p[$o],$p[$o+1],$p[$o+2])
      $bxr=$cx+($x*$SC); $byr=$cy+16+($y*$SC)
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $cc), $bxr, $byr, $SC, $SC)}}
  }
}
$g.Dispose()
$out=Join-Path 'FOR REVIEW' 'r04-infantry-values.png'
$bmp.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $out).Length/1024); $bmp.Dispose()
Write-Host ('infantry value sweep -> ' + $out + ' (' + $kb + ' KB)')
