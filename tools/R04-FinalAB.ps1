# R04-FinalAB.ps1 - decisive A/B for the hard cells: banded vs continuous shading, each with the
# mask-driven value fit. Continuous keeps texture detail; banded gives flat planes.
# Judged at native 60x48.
param([string]$OutDir = 'mod\work\ui\render\r04ab')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$RW=480;$RH=384
function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$p){
  $b=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $r=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd=$b.LockBits($r,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bg=New-Object byte[] ($w*$h*4)
  for($i=0;$i -lt ($w*$h*4);$i+=4){$bg[$i]=$px[$i+2];$bg[$i+1]=$px[$i+1];$bg[$i+2]=$px[$i];$bg[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bg,0,$bd.Scan0,$w*$h*4)
  $b.UnlockBits($bd); $b.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}
function FitMask($rc,$rm,[double]$Lo=44,[double]$Hi=240){
  $vals=New-Object System.Collections.Generic.List[double]
  for($i=0;$i -lt ($RW*$RH);$i++){ if($rm.Px[$i*4] -lt 128){continue}; $o=$i*4
    $vals.Add(0.299*$rc.Px[$o]+0.587*$rc.Px[$o+1]+0.114*$rc.Px[$o+2]) }
  if($vals.Count -lt 200){ return $rc.Px }
  $vals.Sort()
  $p3=$vals[[int]($vals.Count*0.02)]; $p97=$vals[[int]($vals.Count*0.98)]
  if($p97-$p3 -lt 10){ $p97=$p3+10 }
  $k=($Hi-$Lo)/($p97-$p3)
  $out=New-Object byte[] ($RW*$RH*4)
  for($i=0;$i -lt ($RW*$RH);$i++){
    $o=$i*4
    if($rm.Px[$o] -lt 128){ $out[$o]=$rc.Px[$o];$out[$o+1]=$rc.Px[$o+1];$out[$o+2]=$rc.Px[$o+2];$out[$o+3]=255; continue }
    $r0=$rc.Px[$o];$g0=$rc.Px[$o+1];$b0=$rc.Px[$o+2]
    $l0=0.299*$r0+0.587*$g0+0.114*$b0
    $l1=($l0-$p3)*$k+$Lo
    if($l1 -lt 0){$l1=0}; if($l1 -gt 255){$l1=255}
    $rr=$l1+($r0-$l0)*1.10; $gg=$l1+($g0-$l0)*1.10; $bb=$l1+($b0-$l0)*1.10
    if($rr -lt 0){$rr=0}; if($rr -gt 255){$rr=255}
    if($gg -lt 0){$gg=0}; if($gg -gt 255){$gg=255}
    if($bb -lt 0){$bb=0}; if($bb -gt 255){$bb=255}
    $out[$o]=[byte]$rr;$out[$o+1]=[byte]$gg;$out[$o+2]=[byte]$bb;$out[$o+3]=255 }
  return $out
}
$cells = @(
  @{ n='himars'; m='UKRY1HIMARS.w3d'; az=310; el=16; piv='TURRETEL=x,62'; hide=''; pose=''; skel=''; cat='vehicle' },
  @{ n='scudlaunch'; m='UKRY1HIMARS.w3d'; az=230; el=16; piv='TURRETEL=x,62'; hide=''; pose=''; skel=''; cat='vehicle' },
  @{ n='scudstorm'; m='UKRH1SCUD_A1.w3d'; az=190; el=18; piv=''; hide=''; pose=''; skel=''; cat='building' }
)
$cfgs = @(
  @{ t='b4_band'; nb=4; base=126; amb=0.62; key=0.88; fill=0.34; rim=0.62; spec=0.42; desat=0.45 },
  @{ t='b0_cont'; nb=0; base=126; amb=0.62; key=0.88; fill=0.34; rim=0.62; spec=0.42; desat=0.45 },
  @{ t='b0_bright'; nb=0; base=175; amb=0.80; key=0.95; fill=0.45; rim=0.65; spec=0.50; desat=0.55 }
)
$SC=4; $cw=60*$SC+6; $chh=48*$SC+20
$bmp=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$cfgs.Count+8), ($chh*$cells.Count+8)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,13,16))
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',8
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,225,230))
for($ri=0;$ri -lt $cells.Count;$ri++){
  $c=$cells[$ri]
  for($ci=0;$ci -lt $cfgs.Count;$ci++){
    $v=$cfgs[$ci]
    $skp=''; if($c.skel){$skp=Join-Path 'mod\work\ui\render\skel' $c.skel}
    $a=@{ Model=('mod\uk\Art\W3D\'+$c.m); TexDir='mod\uk\Art\Textures'; Skeleton=$skp
      Hide=$c.hide; Pose=$c.pose; PivotRot=$c.piv; W=$RW; H=$RH; Az=[double]$c.az; El=[double]$c.el
      Fill=0.94; Horizon=0.55; Amb=[double]$v.amb; Key=[double]$v.key; FillL=[double]$v.fill
      Cap=255; Sharpen=0.0; Outline=1; Scene='dusk'; Rim=[double]$v.rim; SceneSeed=3.7
      Focal=8.5; Smooth=1; BgTone=1; GroundBlur=0.65; Bands=[int]$v.nb; UpBias=0.55
      SpecK=[double]$v.spec; Desat=[double]$v.desat; BaseVal=[double]$v.base }
    $rc = Invoke-W3DRender @a
    $a['Mask']=1
    $rm = Invoke-W3DRender @a
    $px = FitMask $rc $rm
    $p240=[W3DRenderLib.Renderer]::Downsample2x($px,$RW,$RH)
    $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
    $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
    $cx=$ci*$cw+4; $cy=$ri*$chh+4
    $g.DrawString(($c.n+' '+$v.t), $font, $br, $cx, $cy)
    for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
      $o=($y*60+$x)*4
      $cc=[System.Drawing.Color]::FromArgb(255,$p[$o],$p[$o+1],$p[$o+2])
      $bxr=$cx+($x*$SC); $byr=$cy+16+($y*$SC)
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $cc),$bxr,$byr,$SC,$SC)}}
  }
}
$g.Dispose()
$out=Join-Path 'FOR REVIEW' 'r04-final-ab.png'
$bmp.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $out).Length/1024); $bmp.Dispose()
Write-Host ('final A/B -> ' + $out + ' (' + $kb + ' KB)')
