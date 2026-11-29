# R04-Band.ps1 - test value-banding + higher elevation + up-bias on the vehicles the user
# called "blobs", and render the results at NATIVE 60x48 for judgement.
param([string]$OutDir = 'mod\work\ui\render\r04band')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'

function SavePng([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra = New-Object byte[] ($w * $h * 4)
  for ($i = 0; $i -lt ($w*$h*4); $i += 4) { $bgra[$i]=$px[$i+2]; $bgra[$i+1]=$px[$i+1]; $bgra[$i+2]=$px[$i]; $bgra[$i+3]=255 }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w*$h*4)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# 4x nearest preview of a 60x48 buffer, so the reviewer sees the DELIVERED pixels enlarged
function Preview([byte[]]$p, [int]$w, [int]$h, [string]$path, [int]$s = 4) {
  $bw = $w*$s; $bh = $h*$s
  $big = New-Object 'byte[]' ($bw*$bh*4)
  for ($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){
    $so = (([int]($y/$s))*$w + [int]($x/$s))*4
    $do = (($y*$bw)+$x)*4
    $big[$do]=$p[$so]; $big[$do+1]=$p[$so+1]; $big[$do+2]=$p[$so+2]; $big[$do+3]=255 } }
  SavePng $big $bw $bh $path
}

$RW = 480; $RH = 384
# variant grid: elevation x bands
$jobs = @(
  @{ n='UKRY1HIMARS.w3d'; tag='himars'; az=206 },
  @{ n='UKRH1SCUD_A1.w3d'; tag='scudstorm'; az=208 }
)
foreach ($j in $jobs) {
  foreach ($el in @(17, 32, 40)) {
    foreach ($nb in @(0, 4, 6)) {
      $r = Invoke-W3DRender -Model (Join-Path $w3d $j.n) -TexDir $tex `
            -W $RW -H $RH -Az $j.az -El $el -Fill 0.90 -Horizon 0.55 `
            -Amb 0.52 -Key 0.62 -FillL 0.22 -Cap 255 -Sharpen 0.0 -Outline 1 `
            -Scene dusk -Rim 0.55 -SceneSeed 3.7 -Focal 9.0 -Smooth 1 -BgTone 1 -GroundBlur 0.65 `
            -Bands $nb -UpBias 0.55 -SpecK 0.35
      $p240 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, $RW, $RH)
      $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)
      $p    = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
      Preview $p 60 48 (Join-Path $OutDir ('{0}_el{1}_b{2}.png' -f $j.tag, $el, $nb)) 4
      Write-Host ('{0} el={1} bands={2} faces={3}' -f $j.tag, $el, $nb, $r.Faces)
    }
  }
}
Write-Host 'done'

