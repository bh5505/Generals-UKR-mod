# R04-WeakSweep.ps1 - targeted angle/rotation sweep for the cells that still do not read:
# the two HIMARS-family cells, the flying-wing gunship, and the SCUD battery.
param([string]$OutDir = 'mod\work\ui\render\r04weak')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$RW=480;$RH=384
$SC=4; $cw=60*$SC+6; $chh=48*$SC+20

# row = subject variant, col = camera variant
$rows = @(
  @{ n='scudl'; m='UKRY1HIMARS.w3d'; piv='TURRETEL=x,62'; hide=''; bv=126; amb=0.62; key=0.88; fill=0.34; rim=0.62; nb=4; desat=0.45;
     cams=@('300,14','285,10','310,20','270,12','330,18','300,24') },
  @{ n='infls'; m='UKRY1HIMARS.w3d'; piv='TURRETEL=x,20'; hide=''; bv=126; amb=0.62; key=0.88; fill=0.34; rim=0.62; nb=4; desat=0.30;
     cams=@('200,14','215,10','185,18','230,16','160,12','200,22') },
  @{ n='gunship'; m='UKRC3LIUTYI.w3d'; piv=''; hide=''; bv=150; amb=0.72; key=0.90; fill=0.40; rim=0.62; nb=4; desat=0.20;
     cams=@('196,10','170,8','220,12','150,6','240,14','196,20') },
  @{ n='scudst'; m='UKRH1SCUD_A1.w3d'; piv=''; hide=''; bv=132; amb=0.66; key=0.86; fill=0.36; rim=0.48; nb=4; desat=0.78;
     cams=@('212,22','190,18','235,26','200,14','250,20','212,34') }
)
$maxc = 6
$bmp=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$maxc+8), ($chh*$rows.Count+8)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,13,16))
$font=New-Object System.Drawing.Font -ArgumentList 'Consolas',8
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,225,230))
for($ri=0;$ri -lt $rows.Count;$ri++){
  $s=$rows[$ri]
  $cams = @($s.cams -split ',')
  $nn = [int]($cams.Count / 2)
  $k = 0
  while ($k -lt $nn) {
    $az=[double]$cams[$k*2]; $el=[double]$cams[$k*2+1]
    $r = Invoke-W3DRender -Model ('mod\uk\Art\W3D\'+$s.m) -TexDir 'mod\uk\Art\Textures' -Hide $s.hide -PivotRot $s.piv `
          -W $RW -H $RH -Az $az -El $el -Fill 0.93 -Horizon 0.55 `
          -Amb ([double]$s.amb) -Key ([double]$s.key) -FillL ([double]$s.fill) -Cap 255 -Sharpen 0.0 -Outline 1 `
          -Scene dusk -Rim ([double]$s.rim) -SceneSeed 3.7 -Focal 8.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
          -Bands ([int]$s.nb) -UpBias 0.55 -SpecK 0.40 -Desat ([double]$s.desat) -BaseVal ([double]$s.bv)
    $p240=[W3DRenderLib.Renderer]::Downsample2x($r.Px,$RW,$RH)
    $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
    $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
    $cx=$k*$cw+4; $cy=$ri*$chh+4
    $g.DrawString(('{0} az{1}/el{2}' -f $s.n, $az, $el), $font, $br, $cx, $cy)
    for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
      $o=($y*60+$x)*4
      $cc=[System.Drawing.Color]::FromArgb(255,$p[$o],$p[$o+1],$p[$o+2])
      $bxr=$cx+($x*$SC); $byr=$cy+16+($y*$SC)
      $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $cc), $bxr, $byr, $SC, $SC)}}
    $k++
  }
}
$g.Dispose()
$out=Join-Path 'FOR REVIEW' 'r04-weak-cells.png'
$bmp.Save($out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $out).Length/1024); $bmp.Dispose()
Write-Host ('weak-cell sweep -> ' + $out + ' (' + $kb + ' KB)')
