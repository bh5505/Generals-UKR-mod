# B07-Montage.ps1 - one labelled preview of rendered cells (portraits or cameos)
param(
  [string]$CellsDir = 'mod\work\ui\render\cells',
  [string]$Out = 'mod\work\ui\render\B07-montage-portraits.png',
  [int]$Scale = 1,
  [int]$Cell = 120,
  [string]$Ids = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadTgaCell([string]$path, [int]$w, [int]$h) {
  $b = [IO.File]::ReadAllBytes($path)
  $tw = [int]$b[12] + 256 * [int]$b[13]
  $th = [int]$b[14] + 256 * [int]$b[15]
  if ($tw -ne $w -or $th -ne $h) { throw ('bad size in ' + $path + ': ' + $tw + 'x' + $th) }
  $px = New-Object 'System.Drawing.Color[]' ($w * $h)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $px[$iy * $w + $x] = [System.Drawing.Color]::FromArgb(255, $b[$o + 2], $b[$o + 1], $b[$o])
    }
  }
  return $px
}

# id list from the identities TSV
$rows = New-Object System.Collections.ArrayList
foreach ($line in [IO.File]::ReadLines('mod\work\ui\B07-identities.tsv')) {
  if ($line -match '^id\s' -or $line -match '^\s*$') { continue }
  $p = $line -split "`t"
  if ($Ids -and $Ids -notmatch $p[0]) { continue }
  [void]$rows.Add([pscustomobject]@{ id = $p[0]; label = $p[1] })
}
$h = [int]($Cell * 0.8)
$cellW = ($Cell * $Scale) + 6
$cellH = ($h * $Scale) + 26
$cols = [int][Math]::Max(1, [Math]::Floor(940 / $cellW))
$nRows = [int][Math]::Ceiling($rows.Count / $cols)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList (($cellW * $cols) + 8), (($cellH * $nRows) + 8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 18, 18, 22))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 8
$col = [System.Drawing.Color]::FromArgb(255, 210, 210, 210)
$brush = New-Object System.Drawing.SolidBrush -ArgumentList $col
$i = 0
foreach ($r in $rows) {
  $f = Join-Path $CellsDir ($r.id + '_' + $Cell + '.tga')
  if (-not (Test-Path $f)) { Write-Host ('missing: ' + $f); $i++; continue }
  $px = ReadTgaCell $f $Cell $h
  $cx = ($i % $cols) * $cellW + 4
  $cy = [int]([Math]::Floor($i / $cols)) * $cellH + 4
  $g.DrawString($r.id, $font, $brush, $cx, $cy)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $Cell; $x++) {
      $c = $px[$y * $Cell + $x]
      if ($Scale -eq 1) {
        $bmp.SetPixel($cx + $x, $cy + 16 + $y, $c)
      } else {
        for ($sy = 0; $sy -lt $Scale; $sy++) {
          for ($sx = 0; $sx -lt $Scale; $sx++) {
            $bmp.SetPixel($cx + $x * $Scale + $sx, $cy + 16 + $y * $Scale + $sy, $c)
          }
        }
      }
    }
  }
  $i++
}
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
Write-Host ('montage (' + $rows.Count + ' cells) -> ' + $Out)
