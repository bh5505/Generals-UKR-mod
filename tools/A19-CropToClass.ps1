# A19-CropToClass.ps1 - crop a subject out of a raw 800x600 game capture, scale to the
# class sizes, grade to the retail cameo target (lum ~140, sat ~28%), save master + cells.
#
# The crop is a 5:4 window centred on (-Cx,-Cy); -Size gives the crop WIDTH (height = w*4/5).
# Everything is numeric; the only image read into context is an optional scaled preview.
param(
  [Parameter(Mandatory=$true)][string]$Src,
  [Parameter(Mandatory=$true)][string]$Name,
  [Parameter(Mandatory=$true)][int]$Cx,
  [Parameter(Mandatory=$true)][int]$Cy,
  [int]$Size = 300,              # crop width in source pixels (height = 4/5 of it)
  [string]$OutDir = 'mod\work\capture\cells',
  [double]$LumTarget = 140.4,    # measured retail cameo mean (A19-RetailGradeTarget)
  [double]$SatTarget = 27.7,
  [string]$Heal = '',            # "y0,h" in master (240x192) coords: rows y0..y0+h are replaced
                                 # by the rows h+1 above them (kills health bars / UI lines)
  [switch]$NoGrade,
  [switch]$Preview
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$w = 'C:\Users\libby\Default Project'
New-Item -ItemType Directory -Force (Join-Path $w $OutDir) | Out-Null

$img = [System.Drawing.Bitmap]::FromFile((Join-Path $w $Src))
$H = [int]([double]$Size * 4.0 / 5.0)
$x0 = $Cx - [int]($Size / 2); $y0 = $Cy - [int]($H / 2)
# clamp inside the frame
if ($x0 -lt 0) { $x0 = 0 }; if ($y0 -lt 0) { $y0 = 0 }
if ($x0 + $Size -gt $img.Width) { $x0 = $img.Width - $Size }
if ($y0 + $H -gt $img.Height) { $y0 = $img.Height - $H }

# ---- measure the raw crop
$lum = 0.0; $sat = 0.0; $n = 0
for ($y = $y0; $y -lt $y0 + $H; $y += 2) {
  for ($x = $x0; $x -lt $x0 + $Size; $x += 2) {
    $p = $img.GetPixel($x, $y)
    $lum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B)
    $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
    $sat += if ($mx -gt 0) { ($mx - $mn) / $mx } else { 0 }
    $n++
  }
}
$lum0 = $lum / $n; $sat0 = ($sat / $n) * 100.0

# ---- crop + scale to master 240x192
$crop = New-Object System.Drawing.Rectangle($x0, $y0, $Size, $H)
$master = New-Object System.Drawing.Bitmap(240, 192)
$g = [System.Drawing.Graphics]::FromImage($master)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($img, (New-Object System.Drawing.Rectangle(0, 0, 240, 192)), $crop, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose()
$img.Dispose()

# ---- grade: multiplicative gain to hit the lum target, then saturation lerp - one ColorMatrix
# ---- grade: gamma to reach the lum target (avoids gain clipping), small gain trim,
# then saturation lerp - one ImageAttributes pass (ColorMatrix + SetGamma).
$gamma = 1.0; $gain = 1.0; $beta = 1.0
if (-not $NoGrade) {
  $m01 = [Math]::Max(1.0, $lum0) / 255.0
  $g0 = [Math]::Log($LumTarget / 255.0) / [Math]::Log($m01)
  $gamma = [Math]::Max(0.55, [Math]::Min(1.5, $g0))
  $meanAfter = 255.0 * [Math]::Pow($m01, $gamma)
  $gain = [Math]::Max(0.8, [Math]::Min(1.35, $LumTarget / [Math]::Max(1.0, $meanAfter)))
  $beta = [Math]::Max(0.55, [Math]::Min(1.5, (1.0 + ($SatTarget - $sat0) / 100.0)))
}
$ub = 1.0 - $beta
$gr = New-Object System.Drawing.Imaging.ColorMatrix
# saturation matrix (row-vector convention): row k = luminance weights with beta on diagonal k
$gr.Matrix00 = $gain * ($beta + $ub * 0.299); $gr.Matrix01 = $gain * ($ub * 0.587); $gr.Matrix02 = $gain * ($ub * 0.114)
$gr.Matrix10 = $gain * ($ub * 0.299); $gr.Matrix11 = $gain * ($beta + $ub * 0.587); $gr.Matrix12 = $gain * ($ub * 0.114)
$gr.Matrix20 = $gain * ($ub * 0.299); $gr.Matrix21 = $gain * ($ub * 0.587); $gr.Matrix22 = $gain * ($beta + $ub * 0.114)
$gr.Matrix33 = 1.0; $gr.Matrix44 = 1.0
$ia = New-Object System.Drawing.Imaging.ImageAttributes
$ia.SetColorMatrix($gr)
$ia.SetGamma([float]$gamma)
$src2 = $master.Clone()
$g = [System.Drawing.Graphics]::FromImage($master)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($src2, (New-Object System.Drawing.Rectangle(0, 0, 240, 192)), 0, 0, 240, 192, [System.Drawing.GraphicsUnit]::Pixel, $ia)
$g.Dispose(); $src2.Dispose(); $ia.Dispose()

# ---- heal band (post-grade): replace rows y0..y0+h with the rows h+1 above them
if ($Heal -match '^(\d+),(\d+)$') {
  $hy0 = [int]$Matches[1]; $hh = [int]$Matches[2]
  for ($x = 0; $x -lt 240; $x++) {
    for ($yy = $hy0; $yy -lt $hy0 + $hh; $yy++) {
      if ($yy - $hh - 2 -lt 0) { break }
      $p = $master.GetPixel($x, $yy - $hh - 2)
      $master.SetPixel($x, $yy, $p)
    }
  }
}

# ---- re-measure graded
$lum = 0.0; $sat = 0.0; $n = 0
for ($y = 0; $y -lt 192; $y += 2) {
  for ($x = 0; $x -lt 240; $x += 2) {
    $p = $master.GetPixel($x, $y)
    $lum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B)
    $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
    $sat += if ($mx -gt 0) { ($mx - $mn) / $mx } else { 0 }
    $n++
  }
}
$lum1 = $lum / $n; $sat1 = ($sat / $n) * 100.0

# ---- save master + the two class cells
$masterPng = Join-Path $w ($OutDir + '\' + $Name + '_m240.png')
$master.Save($masterPng, [System.Drawing.Imaging.ImageFormat]::Png)
foreach ($sz in @(120, 60)) {
  $small = New-Object System.Drawing.Bitmap($sz, [int]($sz * 4 / 5))
  $g = [System.Drawing.Graphics]::FromImage($small)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.DrawImage($master, (New-Object System.Drawing.Rectangle(0, 0, $sz, [int]($sz * 4 / 5))), (New-Object System.Drawing.Rectangle(0, 0, 240, 192)), [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  $tag = if ($sz -eq 120) { '_p120' } else { '_c060' }
  $small.Save((Join-Path $w ($OutDir + '\' + $Name + $tag + '.png')), [System.Drawing.Imaging.ImageFormat]::Png)
  $small.Dispose()
}
$master.Dispose()

$row = "{0}`t{1}`t{2},{3}`t{4}x{5}`tlum {6}->{7}`tsat {8}%->{9}%`tgain {10}" -f $Name, $Src, $x0, $y0, $Size, $H, [Math]::Round($lum0, 1), [Math]::Round($lum1, 1), [Math]::Round($sat0, 1), [Math]::Round($sat1, 1), [Math]::Round($gain, 2)
Add-Content -Path (Join-Path $w ($OutDir + '\cells.log')) -Value $row -Encoding ASCII
$row
if ($Preview) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A19-TgaToPng2.ps1') -Path $masterPng -Scale 2
}
