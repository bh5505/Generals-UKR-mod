# AD-CellSheet.ps1 - montage MappedImage cells at native size, resolving each cell's OWN texture
# from the INI. A montage that assumes one sheet shows the WRONG cell and silently "verifies" nothing
# (cost me one round today: ukr_upg_mig lives on ukr_ui_sci60.tga, not ukr_ui_cameos.tga).
param(
  [string]$Names = '',        # comma-separated MappedImage names
  [string]$OutFile = '',
  [int]$Scale = 4,
  [int]$Cols = 3,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent
$tex = Join-Path $root 'mod\uk\Art\Textures'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

function Get-CellTable([string]$iniPath) {
  $tbl = @{}
  $lines = [System.IO.File]::ReadAllLines($iniPath)
  $cur = $null; $tx = ''; $co = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $t = $lines[$i] -replace '\s*;.*$', ''
    if ($t -match '^\s*MappedImage\s+(\S+)\s*$') { $cur = $matches[1]; $tx = ''; $co = $null; continue }
    if (-not $cur) { continue }
    if ($t -match '^\s*Texture\s*=\s*(\S+)') { $tx = $matches[1]; continue }
    if ($t -match '^\s*Coords\s*=\s*(.+)$') {
      $n = @([regex]::Matches($matches[1], '-?\d+') | ForEach-Object { [int]$_.Value })
      if ($n.Count -ge 4) { $co = @($n[0], $n[1], $n[2], $n[3]) }
      continue
    }
    if ($t -match '^\s*End\s*$') {
      if ($tx -and $co) { $tbl[$cur] = [pscustomobject]@{ Name = $cur; Texture = $tx; L = $co[0]; T = $co[1]; R = $co[2]; B = $co[3] } }
      $cur = $null
    }
  }
  return $tbl
}

$tbl = Get-CellTable $ini

if ($SelfTest) {
  '=== SELF-TEST: two cells on DIFFERENT sheets must read from their own sheet ==='
  $a = $tbl['ukr_upg_mig']; $b = $tbl['UkrSURebel']
  '  ukr_upg_mig  -> {0}' -f $a.Texture
  '  UkrSURebel   -> {0}' -f $b.Texture
  $ok = ($a.Texture -ne $b.Texture)
  '  distinct sheets = {0}' -f $ok
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

$list = @($Names -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
if ($list.Count -eq 0) { 'ABORT: -Names required'; exit 1 }

$items = New-Object 'System.Collections.Generic.List[object]'
$sheets = @{}
foreach ($n in $list) {
  if (-not $tbl.ContainsKey($n)) { 'ABORT: cell not found: ' + $n; exit 1 }
  $c = $tbl[$n]
  if (-not $sheets.ContainsKey($c.Texture)) { $sheets[$c.Texture] = Read-Tga (Join-Path $tex $c.Texture) }
  $items.Add([pscustomobject]@{ Name = $n; Tex = $c.Texture; L = $c.L; T = $c.T; W = ($c.R - $c.L); H = ($c.B - $c.T) })
  '  {0,-24} {1,-22} {2,3},{3,3} {4}x{5}' -f $n, $c.Texture, $c.L, $c.T, ($c.R - $c.L), ($c.B - $c.T)
}

$rowsN = [int][Math]::Ceiling($items.Count / [double]$Cols)
$pad = 6; $labH = 12
$maxW = 0; $maxH = 0
foreach ($it in $items) { if ($it.W -gt $maxW) { $maxW = $it.W }; if ($it.H -gt $maxH) { $maxH = $it.H } }
$cellW = $maxW * $Scale; $cellH = $maxH * $Scale
$W = $Cols * ($cellW + $pad) + $pad
$H = $rowsN * ($cellH + $labH + $pad) + $pad
$card = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($card)
$g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font('Consolas', 7)
$br = [System.Drawing.Brushes]::White
for ($i = 0; $i -lt $items.Count; $i++) {
  $it = $items[$i]
  $col = $i % $Cols; $row = [int][Math]::Floor($i / $Cols)
  $x = $pad + $col * ($cellW + $pad)
  $y = $pad + $row * ($cellH + $labH + $pad)
  $sheetBmp = $sheets[$it.Tex]
  $dst = New-Object System.Drawing.Rectangle($x, $y, ($it.W * $Scale), ($it.H * $Scale))
  $src = New-Object System.Drawing.Rectangle($it.L, $it.T, $it.W, $it.H)
  $g.DrawImage($sheetBmp, $dst, $src, [System.Drawing.GraphicsUnit]::Pixel)
  $g.DrawString($it.Name, $font, $br, [single]$x, [single]($y + $cellH + 1))
}
$g.Dispose()
foreach ($k in $sheets.Keys) { $sheets[$k].Dispose() }
$card.Save((Join-Path $root $OutFile), [System.Drawing.Imaging.ImageFormat]::Png)
"wrote $OutFile  ${W}x${H}  ({0} cells, {1} sheet(s), native cells at {2}x)" -f $items.Count, $sheets.Count, $Scale
$card.Dispose()
