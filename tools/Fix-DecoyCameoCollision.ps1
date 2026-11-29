# Fix-DecoyCameoCollision.ps1
# REAL CONFIG BUG: two pairs of MappedImages point at the SAME cell coordinates, so the decoy
# units cannot have their own art at all:
#
#     UkrSUScorpion       = UkrSUInflatableT72     @ 249,201
#     UkrSUScudLauncher   = UkrSUInflatableHimars  @ 311,201
#
# A decoy that looks EXACTLY like the real thing in the build bar is also a gameplay problem: the
# player cannot tell which button buys the cheap inflatable and which buys the real launcher.
#
# This moves each decoy to a free cell and draws it as an unmistakably INFLATABLE vehicle:
#   - soft, rounded silhouette (no hard edges)
#   - visible seams / panel stitching
#   - a blower hose at the base
#   - slightly deflated sag
# while the real units keep the existing art untouched.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$hcPath = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$bkDir = Join-Path $root 'mod\work\art\backup-decoycells'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

function Read-Sheet([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $w + $x) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $a = if ($div -eq 4) { $b[$o+3] } else { 255 }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $b[$o+2], $b[$o+1], $b[$o]))
    }
  }
  return @{ Bmp=$bmp; W=$w; H=$h; Bpp=$bpp }
}
function Write-Sheet($sheet, [string]$path) {
  $w=$sheet.W; $h=$sheet.H; $div=[int]($sheet.Bpp/8)
  $hdr = New-Object byte[] 18
  $hdr[2]=2
  $hdr[12]=$w -band 0xFF; $hdr[13]=($w -shr 8) -band 0xFF
  $hdr[14]=$h -band 0xFF; $hdr[15]=($h -shr 8) -band 0xFF
  $hdr[16]=$sheet.Bpp; $hdr[17]=0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y=0; $y -lt $h; $y++) { for ($x=0; $x -lt $w; $x++) {
    $c = $sheet.Bmp.GetPixel($x,$y)
    $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
    if ($div -eq 4) { $out.Add($c.A) }
  } }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

# Draw an inflatable decoy: a soft rounded hull, seams, blower hose, sag.
function Draw-Inflatable($cw, $ch, [string]$kind) {
  $bmp = New-Object System.Drawing.Bitmap $cw, $ch
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $rect = New-Object System.Drawing.Rectangle 0,0,$cw,$ch

  # ground plane
  $gTop = [System.Drawing.Color]::FromArgb(255,62,66,54)
  $gBot = [System.Drawing.Color]::FromArgb(255,26,28,22)
  $gb = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $gTop, $gBot, 90
  $g.FillRectangle($gb, $rect); $gb.Dispose()

  # rubber-cloth palette - pale, dull, obviously not steel
  $rubTop  = [System.Drawing.Color]::FromArgb(255,168,172,150)
  $rubMid  = [System.Drawing.Color]::FromArgb(255,128,134,112)
  $rubDark = [System.Drawing.Color]::FromArgb(255,74,78,62)
  $seam    = [System.Drawing.Color]::FromArgb(255,58,60,48)
  $hose    = [System.Drawing.Color]::FromArgb(255,44,46,38)

  # --- the hull: a fat rounded blob, flatter on the bottom (deflated sag)
  $hull = New-Object System.Drawing.Drawing2D.GraphicsPath
  if ($kind -eq 'tank') {
    # body
    $hull.AddEllipse(6, 18, 44, 20)
    # turret - a small balloon on top
    $hull.AddEllipse(20, 10, 20, 13)
    # gun barrel: soft tapered tube, slightly drooping
    $hull.AddPolygon([System.Drawing.PointF[]]@(
      (New-Object System.Drawing.PointF 38,15),
      (New-Object System.Drawing.PointF 58,19),
      (New-Object System.Drawing.PointF 58,23),
      (New-Object System.Drawing.PointF 38,22)
    ))
  } else {
    # launcher truck: cab + a slanted launch pack
    $hull.AddEllipse(5, 22, 52, 15)
    $hull.AddPolygon([System.Drawing.PointF[]]@(
      (New-Object System.Drawing.PointF 16,12),
      (New-Object System.Drawing.PointF 44,7),
      (New-Object System.Drawing.PointF 46,22),
      (New-Object System.Drawing.PointF 16,24)
    ))
  }
  $fill = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $rubTop, $rubDark, 75
  $g.FillPath($fill, $hull)
  $fill.Dispose()

  # --- deflated shading: a soft darker band along the bottom of the hull
  $shade = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(90, 20, 22, 16))
  $g.FillEllipse($shade, 8, 30, 44, 10)
  $shade.Dispose()

  # --- seams: several short stitched lines across the body
  $seamPen = New-Object System.Drawing.Pen $seam, 1.0
  foreach ($sx in @(16, 26, 36, 46)) {
    $g.DrawLine($seamPen, $sx, 21, ($sx + 2), 34)
  }
  if ($kind -eq 'tank') {
    # turret ring seam
    $g.DrawArc($seamPen, 20, 10, 20, 13, 200, 140)
  } else {
    # long seam down the launch pack
    $g.DrawLine($seamPen, 17, 15, 44, 11)
    $g.DrawLine($seamPen, 18, 20, 45, 16)
  }
  $seamPen.Dispose()

  # --- blower hose at the base: a couple of loops, then off-cell
  $hosePen = New-Object System.Drawing.Pen $hose, 2.0
  $hosePen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $hosePen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $g.DrawBezier($hosePen, 44.0, 36.0, 52.0, 40.0, 40.0, 44.0, 56.0, 45.0)
  $hosePen.Dispose()

  # --- a small blower box so the hose reads as deliberate
  $boxBrush = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(255,58,62,50))
  $g.FillRectangle($boxBrush, 52, 38, 7, 6)
  $boxBrush.Dispose()

  # --- rim highlight: single light from upper-left
  $rim = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(130, 210, 214, 196)), 1.2
  if ($kind -eq 'tank') { $g.DrawArc($rim, 7, 19, 42, 18, 150, 110) }
  else { $g.DrawArc($rim, 6, 23, 50, 13, 150, 110) }
  $rim.Dispose()

  $g.Dispose()
  return $bmp
}

# ---- load sheet + images ----
$sheetPath = Join-Path $texDir 'ukr_ui_cameos.tga'
Copy-Item $sheetPath (Join-Path $bkDir 'ukr_ui_cameos.tga') -Force
Copy-Item $hcPath (Join-Path $bkDir 'UkraineMappedImages.INI') -Force
$sheet = Read-Sheet $sheetPath

$lines = [System.IO.File]::ReadAllLines($hcPath, [System.Text.Encoding]::UTF8)

# --- 1. move the two decoys to free cells and draw their art ---
$moves = @(
  @{ Name='UkrSUInflatableT72';    NewL=311; NewT=251; Kind='tank' },
  @{ Name='UkrSUInflatableHimars'; NewL=373; NewT=251; Kind='launcher' }
)
foreach ($mv in $moves) {
  $img = Draw-Inflatable 60 48 $mv.Kind
  for ($y=0; $y -lt 48; $y++) { for ($x=0; $x -lt 60; $x++) {
    $sheet.Bmp.SetPixel($mv.NewL+$x, $mv.NewT+$y, $img.GetPixel($x,$y)) } }
  $img.Dispose()
  Write-Output ("   drew inflatable art for " + $mv.Name + " at " + $mv.NewL + "," + $mv.NewT)
}

Write-Sheet $sheet $sheetPath
$sheet.Bmp.Dispose()

# --- 2. rewrite the Coords lines for those two images ---
$out = New-Object System.Collections.Generic.List[string]
$pending = $null
for ($i=0; $i -lt $lines.Count; $i++) {
  $line = $lines[$i]
  if ($line -match '^\s*MappedImage\s+(\S+)') { $pending = $matches[1] }
  $mv = $moves | Where-Object { $_.Name -eq $pending } | Select-Object -First 1
  if ($mv -and $line -match '^(\s*Coords\s*=\s*)Left:-?\d+\s+Top:-?\d+\s+Right:-?\d+\s+Bound:?.*$') {
    $newLine = ('{0}Left:{1} Top:{2} Right:{3} Bottom:{4}' -f $matches[1], $mv.NewL, $mv.NewT, ($mv.NewL+60), ($mv.NewT+48))
    $out.Add($newLine)
    Write-Output ("   updated coords: " + $pending)
    continue
  }
  if ($mv -and $line -match '^(\s*Coords\s*=\s*)Left:-?\d+\s+Top:-?\d+\s+Right:-?\d+\s+Bottom:-?\d+') {
    $newLine = ('{0}Left:{1} Top:{2} Right:{3} Bottom:{4}' -f $matches[1], $mv.NewL, $mv.NewT, ($mv.NewL+60), ($mv.NewT+48))
    $out.Add($newLine)
    Write-Output ("   updated coords: " + $pending)
    continue
  }
  $out.Add($line)
}
[System.IO.File]::WriteAllLines($hcPath, $out, [System.Text.UTF8Encoding]::new($false))
'DONE'
