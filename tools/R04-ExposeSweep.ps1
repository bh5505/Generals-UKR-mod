# R04-ExposeSweep.ps1 - sweep light rig + base value so the delivered 60x48 cell spans the full
# tonal range (dark but readable - retail cameos measure mean lum ~120). Judged by looking.
param(
  [string]$OutDir = 'mod\work\ui\render\r04expo',
  [string]$Tag = 'grid'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'; $tex = 'mod\uk\Art\Textures'

function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$path){
  $bmp=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd=$bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra=New-Object byte[] ($w*$h*4)
  for($i=0;$i -lt ($w*$h*4);$i+=4){$bgra[$i]=$px[$i+2];$bgra[$i+1]=$px[$i+1];$bgra[$i+2]=$px[$i];$bgra[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bgra,0,$bd.Scan0,$w*$h*4)
  $bmp.UnlockBits($bd); $bmp.Save($path,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
}

# variants: (amb, key, fill, baseVal, bands)
$variants = @(
  @{ t='a_amb52_base92';  amb=0.52; key=0.62; fill=0.22; bv=92;  nb=4 },
  @{ t='b_amb65_base120'; amb=0.65; key=0.85; fill=0.35; bv=120; nb=4 },
  @{ t='c_amb80_base140'; amb=0.80; key=1.05; fill=0.45; bv=140; nb=4 },
  @{ t='d_amb95_base150'; amb=0.95; key=1.20; fill=0.55; bv=150; nb=4 },
  @{ t='e_amb80_base150_nb5'; amb=0.80; key=1.05; fill=0.45; bv=150; nb=5 },
  @{ t='f_amb95_base165_nb6'; amb=0.95; key=1.20; fill=0.55; bv=165; nb=6 }
)
$subs = @(
  @{ n='UkrSAArtillery';    m='UKRY1HIMARS.w3d';  az=232; el=25; f=0.94; fo=8.0; piv='TURRETEL=x,48'; pose=''; hide=''; skel='' },
  @{ n='UkrSURebel';        m='UKRI1REBEL.w3d';   az=214; el=8;  f=0.96; fo=9.0; piv=''; pose='UIRGRD_ATA'; hide=''; skel='' },
  @{ n='UkrSUPalace';       m='UKRP1PAL.w3d';     az=228; el=24; f=0.86; fo=8.0; piv=''; pose=''; hide=''; skel='' },
  @{ n='UkrSAScout';        m='UKRC4SCOUT.w3d';   az=246; el=34; f=0.92; fo=8.0; piv=''; pose=''; hide=''; skel='' }
)
$RW=480;$RH=384
$SC=4; $cw=60*$SC+6; $chh=48*$SC+20
$bmp=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$variants.Count+8), ($chh*$subs.Count+8)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,13,16))
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',8
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,225,230))
for($si=0;$si -lt $subs.Count;$si++){
  $s=$subs[$si]
  for($vi=0;$vi -lt $variants.Count;$vi++){
    $v=$variants[$vi]
    $skp=''
    if($s.skel){ $skp = Join-Path 'mod\work\ui\render\skel' $s.skel }
    $r = Invoke-W3DRender -Model (Join-Path $w3d $s.m) -TexDir $tex -Skeleton $skp -Hide $s.hide -Pose $s.pose -PivotRot $s.piv `
          -W $RW -H $RH -Az ([double]$s.az) -El ([double]$s.el) -Fill ([double]$s.f) -Horizon 0.55 `
          -Amb ([double]$v.amb) -Key ([double]$v.key) -FillL ([double]$v.fill) -Cap 255 -Sharpen 0.0 -Outline 1 `
          -Scene dusk -Rim 0.55 -SceneSeed 3.7 -Focal ([double]$s.fo) -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
          -Bands ([int]$v.nb) -UpBias 0.55 -SpecK 0.40 -Desat 0.45 -BaseVal ([double]$v.bv)
    $px = $r.Px
    $p240=[W3DRenderLib.Renderer]::Downsample2x($px,$RW,$RH)
    $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
    $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
    $lumS=0.0
    for($i=0;$i -lt (60*48);$i++){$o=$i*4;$lumS += 0.299*$p[$o]+0.587*$p[$o+1]+0.114*$p[$o+2]}
    $cx=$vi*$cw+4; $cy=$si*$chh+4
    $g.DrawString(('{0} lum{1:N0}' -f $v.t, ($lumS/(60*48))), $font, $br, $cx, $cy)
    for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
      $o=($y*60+$x)*4
      $cc=[System.Drawing.Color]::FromArgb(255,$p[$o],$p[$o+1],$p[$o+2])
      $bxr = $cx + ($x*$SC)
      $byr = $cy + 16 + ($y*$SC)
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $cc), $bxr, $byr, $SC, $SC)}}
  }
}
$g.Dispose()
$out = Join-Path 'FOR REVIEW' ('r04-expose-' + $Tag + '.png')
$bmp.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $out).Length/1024); $bmp.Dispose()
Write-Host ('exposure sweep -> ' + $out + ' (' + $kb + ' KB)')

