# R04-RenderTrial.ps1 - the decisive trial: render candidate subjects with the NEW quality knobs
# (smooth normals + neutral backdrop + telephoto), auto-level the subject's tone range, then
# downsample to the real 60x48 cameo size and write a review PNG beside each render.
# Writes only into a scratch dir; no shipped sheet is touched.
param(
  [string]$OutDir = 'mod\work\ui\render\r04trial',
  [string]$Only = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skel = 'mod\work\ui\render\skel'

# name | model | skel | hide | az | el | fill | focal | category
$jobs = @(
  'A_artillery|UKRY1HIMARS.w3d|||205|20|0.90|6.0|vehicle',
  'A_scudlaunch|UKRY1HIMARS.w3d|||320|16|0.92|6.0|vehicle',
  'A_scudstorm|UKRH1SCUD_A1.w3d|||205|26|0.86|6.0|building',
  'B_worker|UKRW1WORKER.w3d|UIWRKR_SKL.W3D|BOX MINED_SKIN|215|12|0.94|6.0|infantry',
  'B_rebel|UKRI1REBEL.w3d|||205|12|0.94|6.0|infantry',
  'B_saboteur|UKRI6SAB.w3d|||240|12|0.94|6.0|infantry',
  'B_hijacker|UKRI5HIJ.w3d|||185|12|0.94|6.0|infantry',
  'C_scout|UKRC4SCOUT.w3d|||200|26|0.90|6.0|air',
  'C_spy|UKRC5SPY.w3d|||235|26|0.90|6.0|air',
  'C_liutyi|UKRC3LIUTYI.w3d|||190|20|0.92|6.0|air',
  'D_palace|UKRP1PAL.w3d|||212|24|0.82|6.0|building',
  'D_cmdhq|UkrCmdHQ.w3d|||198|24|0.82|6.0|building',
  'E_mig|UKRJ1MIG.w3d||UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02|205|20|0.92|6.0|air'
)

# Auto-level: stretch the SUBJECT's own luminance range to a target range, then a mild S-curve.
# This is grading, not invention: it does not move pixels, only maps tone. Needed because the
# mod's donor textures are genuinely dark (measured mean lum 44 on the infantry skin).
function Invoke-AutoLevel {
  param([byte[]]$Px, [int]$W, [int]$H, [double]$TargetLo = 52, [double]$TargetHi = 196, [double]$Contrast = 1.10)
  $n = $W * $H
  # percentile clip on the subject mask only (zbuffer equivalent: pixels that differ from the
  # known backdrop). Cheap mask: a pixel is subject if it is not within 3 levels of its row's
  # background estimate at x=1 and x=W-2 (the backdrop is a smooth ramp).
  $vals = New-Object System.Collections.Generic.List[double]
  for ($y = 0; $y -lt $H; $y++) {
    $bl = 0.299 * $Px[($y * $W) * 4] + 0.587 * $Px[($y * $W) * 4 + 1] + 0.114 * $Px[($y * $W) * 4 + 2]
    for ($x = 2; $x -lt $W - 2; $x++) {
      $o = ($y * $W + $x) * 4
      $l = 0.299 * $Px[$o] + 0.587 * $Px[$o + 1] + 0.114 * $Px[$o + 2]
      if ([Math]::Abs($l - $bl) -gt 12) { $vals.Add($l) }
    }
  }
  if ($vals.Count -lt 64) { return $Px }
  $vals.Sort()
  $lo = $vals[[int]($vals.Count * 0.06)]
  $hi = $vals[[int]($vals.Count * 0.94)]
  if ($hi - $lo -lt 8) { return $Px }
  $k = ($TargetHi - $TargetLo) / ($hi - $lo)
  $lut = New-Object byte[] 256
  for ($v = 0; $v -lt 256; $v++) {
    $x2 = ($v - $lo) * $k + $TargetLo
    $x2 = $x2 / 255.0
    $x2 = 0.5 + ($x2 - 0.5) * $Contrast
    if ($x2 -lt 0) { $x2 = 0 }; if ($x2 -gt 1) { $x2 = 1 }
    $lut[$v] = [byte][Math]::Round($x2 * 255)
  }
  $out = New-Object byte[] $Px.Length
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $r = $lut[$Px[$o]]; $g = $lut[$Px[$o+1]]; $b = $lut[$Px[$o+2]]
    # preserve some saturation instead of washing to grey
    $l = 0.299*$Px[$o] + 0.587*$Px[$o+1] + 0.114*$Px[$o+2]
    $l2 = $lut[[int]$l]
    $satK = 1.25
    $rr = $l2 + ($Px[$o] - $l) * $satK
    $gg = $l2 + ($Px[$o+1] - $l) * $satK
    $bb = $l2 + ($Px[$o+2] - $l) * $satK
    if ($rr -lt 0) { $rr = 0 }; if ($rr -gt 255) { $rr = 255 }
    if ($gg -lt 0) { $gg = 0 }; if ($gg -gt 255) { $gg = 255 }
    if ($bb -lt 0) { $bb = 0 }; if ($bb -gt 255) { $bb = 255 }
    $out[$o] = [byte]$rr; $out[$o+1] = [byte]$gg; $out[$o+2] = [byte]$bb; $out[$o+3] = 255
  }
  return $out
}

Add-Type -AssemblyName System.Drawing
function SavePng([byte[]]$px, [int]$w, [int]$h, [string]$path, [int]$scale = 1) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList ($w * $scale), ($h * $scale)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $sm = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $sm.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra = New-Object byte[] ($w * $h * 4)
  for ($i = 0; $i -lt ($w * $h * 4); $i += 4) {
    $bgra[$i] = $px[$i+2]; $bgra[$i+1] = $px[$i+1]; $bgra[$i+2] = $px[$i]; $bgra[$i+3] = 255
  }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w * $h * 4)
  $sm.UnlockBits($bd)
  $g.DrawImage($sm, 0, 0, $w * $scale, $h * $scale)
  $g.Dispose(); $sm.Dispose()
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

$RW = 300; $RH = 240
foreach ($j in $jobs) {
  $p = $j -split '\|'
  $name = $p[0]; $model = $p[1]; $sk = $p[2]; $hide = $p[3]
  $az = [double]$p[4]; $el = [double]$p[5]; $fill = [double]$p[6]; $focal = [double]$p[7]
  if ($Only -and $name -notmatch $Only) { continue }
  $skp = ''
  if ($sk) { $skp = Join-Path $skel $sk }
  $seed = 0.0
  foreach ($b in [Text.Encoding]::ASCII.GetBytes($name)) { $seed = $seed * 1.31 + $b }
  $seed = ($seed % 89) * 0.37
  $r = Invoke-W3DRender -Model (Join-Path $w3d $model) -TexDir $tex -Skeleton $skp -Hide $hide `
        -W $RW -H $RH -Az $az -El $el -Fill $fill -Horizon 0.55 `
        -Amb 0.78 -Key 0.85 -FillL 0.42 -Cap 205 -Sharpen 0.5 -Outline 1 `
        -Scene dusk -Rim 0.34 -SceneSeed $seed -Focal $focal -Smooth 1 -BgTone 1 -GroundBlur 0.6
  if ($r.Px.Length -eq 0) { Write-Host ('FAIL ' + $name); continue }
  $graded = Invoke-AutoLevel -Px $r.Px -W $RW -H $RH
  SavePng $graded $RW $RH (Join-Path $OutDir ($name + '_300.png')) 1
  # real cameo size: 300x240 -> 60x48 is 5x; do it by successive 2x box downsample then a final fit
  $p150 = [W3DRenderLib.Renderer]::Downsample2x($graded, $RW, $RH)
  $p75 = [W3DRenderLib.Renderer]::Downsample2x($p150, 150, 120)
  # 75x60 -> 60x48: nearest is fine at this ratio; use GDI+ high quality instead
  $tmp = Join-Path $OutDir ('_tmp_' + $name + '.png')
  SavePng $p75 75 60 $tmp 1
  $src = [System.Drawing.Bitmap]::new($tmp)
  $dest = New-Object System.Drawing.Bitmap -ArgumentList 60, 48
  $g2 = [System.Drawing.Graphics]::FromImage($dest)
  $g2.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g2.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $g2.DrawImage($src, 0, 0, 60, 48)
  $g2.Dispose(); $src.Dispose()
  $dest.Save((Join-Path $OutDir ($name + '_60.png')), [System.Drawing.Imaging.ImageFormat]::Png)
  $dest.Dispose()
  Remove-Item $tmp -Force
  Write-Host ('{0,-14} faces={1,-5} miss={2}' -f $name, $r.Faces, $r.TexturesMissing)
}
