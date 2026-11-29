# A12f-Montage.ps1 - ONE montage of the stencil set, written to disk for the orchestrator.
# We do NOT read it into context (image budget rule): the numeric probe is the verification.
param([string]$Out = 'mod\work\ui\render\STENCIL-PASS-montage.png')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$sections = @(
  @{ title = 'ukr_ui_portraits.tga  -  37 identities at 120x96 (stencil)'; dir = 'mod\work\ui\render\stencil'; size = 120; filter = 'UkrPortrait_*' },
  @{ title = 'ukr_ui_cameos.tga  -  build buttons at 60x48'; dir = 'mod\work\ui\render\stencil'; size = 60; filter = 'UkrS*' },
  @{ title = 'ukr_ui_sci60.tga  -  science icons at 60x48'; dir = 'mod\work\ui\render\stencil'; size = 60; filter = 'ukr_sci_*' },
  @{ title = 'ukr_ui_upg60.tga  -  upgrade icons at 60x48'; dir = 'mod\work\ui\render\stencil'; size = 60; filter = 'ukr_upg*' }
)

function ReadCellBmp([string]$path, [int]$w, [int]$h) {
  $b = [IO.File]::ReadAllBytes($path)
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      [void]$bmp.SetPixel($x, $iy, [System.Drawing.Color]::FromArgb(255, $b[$o + 2], $b[$o + 1], $b[$o]))
    }
  }
  return $bmp
}

# assemble: every section's cells in a grid, scaled x2 for the small ones
$scale = 2
$cols = 10
$pad = 8
$titleH = 20
$blocks = @()
foreach ($s in $sections) {
  $files = Get-ChildItem $s.dir -Filter ($s.filter + '_' + $s.size + '.tga') | Sort-Object Name
  if ($files.Count -eq 0) { continue }
  $cellW = $s.size * $scale; $cellH = [int]($s.size * 0.8) * $scale
  $rows = [int][Math]::Ceiling($files.Count / $cols)
  $blocks += [pscustomobject]@{ title = $s.title; files = $files; cw = $cellW; ch = $cellH; rows = $rows; sz = $s.size }
}
$totalH = 0
foreach ($b in $blocks) { $totalH += $titleH + $b.rows * ($b.ch + 4) + $pad }
$maxW = 0
foreach ($b in $blocks) { $w = [Math]::Min($cols, $b.files.Count) * ($b.cw + 4) + $pad; if ($w -gt $maxW) { $maxW = $w } }

$bmp = New-Object System.Drawing.Bitmap -ArgumentList ([int]$maxW), ([int]$totalH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 12, 14, 10))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$col = [System.Drawing.Color]::FromArgb(255, 200, 208, 190)
$brush = New-Object System.Drawing.SolidBrush -ArgumentList $col
$y = 0
foreach ($b in $blocks) {
  $g.DrawString($b.title, $font, $brush, 6, ($y + 3))
  $y += $titleH
  $i = 0
  foreach ($f in $b.files) {
    $h = [int]($b.sz * 0.8)
    $cell = ReadCellBmp $f.FullName $b.sz $h
    $cx = ($i % $cols) * ($b.cw + 4) + $pad
    $cy = $y + [int][Math]::Floor($i / $cols) * ($b.ch + 4)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $g.DrawImage($cell, $cx, $cy, $b.cw, $b.ch)
    $g.DrawRectangle((New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 60, 66, 50)), 1), $cx, $cy, $b.cw, $b.ch)
    $cell.Dispose()
    $i++
  }
  $y += $b.rows * ($b.ch + 4) + $pad
}
$g.Dispose()
New-Item -ItemType Directory -Force -Path (Split-Path $Out) | Out-Null
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host ('montage -> ' + $Out)
Write-Host ('  ' + (Get-Item $Out).Length + ' bytes, ' + [int]$maxW + 'x' + [int]$totalH)
Write-Host ('  sections: ' + $blocks.Count)
foreach ($b in $blocks) { Write-Host ('    ' + $b.files.Count + ' cells  ' + $b.title) }
