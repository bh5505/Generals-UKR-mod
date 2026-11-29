# R04-BgAB.ps1 - A/B the three backdrop modes and two tone-maps on the SAME subjects at the real
# 60x48 delivery size, so the readability choice is made by looking at delivered pixels.
param(
  [string]$OutDir = 'mod\work\ui\render\r04bgab'
)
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
  for ($i = 0; $i -lt ($w * $h * 4); $i += 4) { $bgra[$i]=$px[$i+2]; $bgra[$i+1]=$px[$i+1]; $bgra[$i+2]=$px[$i]; $bgra[$i+3]=255 }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w * $h * 4)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# tone map with an explicit LOW lift: the mod's donor textures measure mean lum 44, so a
# percentile clip alone leaves the subject dark. Stretching to a floor of $OutLo fixes that
# without inventing structure (it is a monotone 1-D map of the subject's own tones).
function ToneMap([byte[]]$px, [int]$w, [int]$h, [double]$OutLo, [double]$OutHi, [double]$SatK) {
  $n = $w * $h
  $hist = New-Object 'int[]' 256
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i*4
    $l = [int](0.299*$px[$o] + 0.587*$px[$o+1] + 0.114*$px[$o+2])
    if ($l -lt 0) { $l = 0 }; if ($l -gt 255) { $l = 255 }
    $hist[$l]++
  }
  $acc = 0; $loV = 0
  for ($v = 0; $v -lt 256; $v++) { $acc += $hist[$v]; if ($acc -ge [int]($n*0.05)) { $loV = $v; break } }
  $acc = 0; $hiV = 255
  for ($v = 0; $v -lt 256; $v++) { $acc += $hist[$v]; if ($acc -ge [int]($n*0.985)) { $hiV = $v; break } }
  if ($hiV - $loV -lt 12) { $hiV = $loV + 12 }
  $k = ($OutHi - $OutLo) / ($hiV - $loV)
  $lut = New-Object byte[] 256
  for ($v = 0; $v -lt 256; $v++) {
    $x = ($v - $loV) * $k + $OutLo
    if ($x -lt 0) { $x = 0 }; if ($x -gt 255) { $x = 255 }
    $lut[$v] = [byte][Math]::Round($x)
  }
  $out = New-Object byte[] ($n*4)
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i*4
    $r=$px[$o]; $g=$px[$o+1]; $b=$px[$o+2]
    $l = 0.299*$r + 0.587*$g + 0.114*$b
    $l2 = $lut[[int]$l]
    $rr = $l2 + ($r - $l)*$SatK; $gg = $l2 + ($g - $l)*$SatK; $bb = $l2 + ($b - $l)*$SatK
    if ($rr -lt 0){$rr=0}; if ($rr -gt 255){$rr=255}
    if ($gg -lt 0){$gg=0}; if ($gg -gt 255){$gg=255}
    if ($bb -lt 0){$bb=0}; if ($bb -gt 255){$bb=255}
    $out[$o]=[byte]$rr; $out[$o+1]=[byte]$gg; $out[$o+2]=[byte]$bb; $out[$o+3]=255
  }
  return $out
}

$subjects = @(
  @{ n='himars'; m='UKRY1HIMARS.w3d'; az=206; el=17; fill=0.90; focal=9.0; hide='' },
  @{ n='palace'; m='UKRP1PAL.w3d'; az=225; el=22; fill=0.84; focal=8.0; hide='' },
  @{ n='rebel'; m='UKRI1REBEL.w3d'; az=212; el=6; fill=0.95; focal=9.0; hide=''; pose='UIRGRD_ATA' },
  @{ n='scout'; m='UKRC4SCOUT.w3d'; az=245; el=24; fill=0.90; focal=8.0; hide='' }
)
$RW = 480; $RH = 384
foreach ($s in $subjects) {
  foreach ($bg in @(1, 2)) {
    $az = [double]$s.az; $el = [double]$s.el; $fl = [double]$s.fill; $fo = [double]$s.focal
    $pz = ''
    if ($s.ContainsKey('pose')) { $pz = $s.pose }
    $r = Invoke-W3DRender -Model (Join-Path $w3d $s.m) -TexDir $tex -Hide $s.hide -Pose $pz `
          -W $RW -H $RH -Az $az -El $el -Fill $fl -Horizon 0.55 `
          -Amb 0.82 -Key 0.78 -FillL 0.40 -Cap 206 -Sharpen 0.45 -Outline 1 `
          -Scene dusk -Rim 0.40 -SceneSeed 3.7 -Focal $fo -Smooth 1 -BgTone $bg -GroundBlur 0.65
    # variant A: conservative, variant B: strong lift
    foreach ($vv in @('A','B')) {
      $lo = 52.0; $hi = 216.0
      if ($vv -eq 'B') { $lo = 96.0; $hi = 236.0 }
      $tm = ToneMap $r.Px $RW $RH $lo $hi 1.25
      $p240 = [W3DRenderLib.Renderer]::Downsample2x($tm, $RW, $RH)      # 480x384 -> 240x192
      $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)    # -> 120x96
      $p = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)        # -> 60x48 (delivery size)
      # 4x preview
      $bw=240; $bh=192; $big = New-Object 'byte[]' ($bw*$bh*4)
      for ($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){
        $so = (([int]($y/4))*60 + [int]($x/4))*4
        $do = (($y*$bw)+$x)*4
        $big[$do]=$p[$so]; $big[$do+1]=$p[$so+1]; $big[$do+2]=$p[$so+2]; $big[$do+3]=255 } }
      SavePng $big $bw $bh (Join-Path $OutDir ('{0}_bg{1}_{2}.png' -f $s.n, $bg, $vv))
    }
  }
}
Write-Host 'done'
