# R04-CellMontage.ps1 - montage arbitrary MappedImage cells from the shipped sheets,
# upscaled with nearest-neighbour so a 60x48 icon is legible in the preview.
# Never writes a full sheet. Output is small by construction (grid of scaled cells).
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir  = 'mod\uk\Art\Textures',
  [string]$Names   = '',
  [string]$Out     = 'FOR REVIEW\r04-preview.png',
  [int]$Scale = 4,
  [string]$CellDir = ''          # if set, read <CellDir>\<name>_60.tga instead of the sheet
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadTgaTop([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $d = [int]($b[16] / 8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + (($sy * $w) + $x) * $d
      $px[$y * $w + $x] = (255 -shl 24) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o]
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

$rects = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines($IniPath)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n = $Matches[1]; tex = ''; l = 0; t = 0; r = 0; b = 0 } }
  elseif ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l = [int]$Matches[1]; $cur.t = [int]$Matches[2]; $cur.r = [int]$Matches[3]; $cur.b = [int]$Matches[4]
    }
    elseif ($line -match '^\s*End') { $rects[$cur.n] = $cur; $cur = $null }
  }
}

$list = @()
if ($Names) { $list = $Names -split ',' }
$sheets = @{}
$cellW = 60; $cellH = 48
$padX = 6; $padTop = 16
$cols = 5
if ($list.Count -gt 0 -and $list.Count -lt 5) { $cols = $list.Count }
$rowsN = [int][Math]::Ceiling($list.Count / $cols)
if ($rowsN -lt 1) { $rowsN = 1 }
$cw = $cellW * $Scale + $padX
$ch = $cellH * $Scale + $padTop + 4
$bmp = New-Object System.Drawing.Bitmap -ArgumentList (($cw * $cols) + 8), (($ch * $rowsN) + 8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 16, 17, 20))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 200, 200, 205))

$i = 0
foreach ($n in $list) {
  $cx = ($i % $cols) * $cw + 4
  $cy = [int][Math]::Floor($i / $cols) * $ch + 4
  $g.DrawString($n, $font, $brush, $cx, $cy)
  $src = $null; $sw = 0; $sh = 0
  if ($CellDir) {
    $f = Join-Path $CellDir ($n + '_60.tga')
    if (Test-Path $f) { $s = ReadTgaTop $f; $src = $s.Px; $sw = $s.W; $sh = $s.H }
  } else {
    if ($rects.ContainsKey($n)) {
      $im = $rects[$n]
      if (-not $sheets.ContainsKey($im.tex)) { $sheets[$im.tex] = ReadTgaTop (Join-Path $TexDir $im.tex) }
      $s = $sheets[$im.tex]
      $sw = $im.r - $im.l; $sh = $im.b - $im.t
      $src = New-Object 'int[]' ($sw * $sh)
      for ($y = 0; $y -lt $sh; $y++) { for ($x = 0; $x -lt $sw; $x++) { $src[$y*$sw+$x] = $s.Px[($im.t+$y)*$s.W + ($im.l+$x)] } }
    }
  }
  if ($src) {
    for ($y = 0; $y -lt $sh; $y++) {
      for ($x = 0; $x -lt $sw; $x++) {
        $c = $src[$y*$sw+$x]
        $col = [System.Drawing.Color]::FromArgb(255, ($c -shr 16) -band 0xFF, ($c -shr 8) -band 0xFF, $c -band 0xFF)
        for ($sy = 0; $sy -lt $Scale; $sy++) { for ($sx = 0; $sx -lt $Scale; $sx++) {
          $px2 = $cx + $x * $Scale + $sx
          $py2 = $cy + $padTop + $y * $Scale + $sy
          if ($px2 -lt $bmp.Width -and $py2 -lt $bmp.Height) { $bmp.SetPixel($px2, $py2, $col) }
        } }
      }
    }
  }
  $i++
}
$g.Dispose()
$dir = Split-Path $Out -Parent
if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$sz = (Get-Item $Out).Length
$bmp.Dispose()
Write-Host ('montage ' + $list.Count + ' cells -> ' + $Out + '  (' + [int]($sz/1024) + ' KB)')
