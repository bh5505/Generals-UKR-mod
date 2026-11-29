# AD-BigMontage.ps1 - montage cells at an exact zoom with a clean caption band,
# so a 60x48 icon can be judged without squashing the label.
# Small by construction: N cells * (cell*zoom) only.
param(
  [string]$Names = '',
  [string]$Out = 'FOR REVIEW\ad-big.png',
  [int]$Zoom = 3,
  [int]$Cols = 4,
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Drawing
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$rects = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0; t=0; r=0; b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $cur = $null }
  }
}
$sheets = @{}
function Get-Sheet([string]$tex) {
  if ($sheets.ContainsKey($tex)) { return $sheets[$tex] }
  $b = [IO.File]::ReadAllBytes((Join-Path $texDir $tex))
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $dd = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $rgb = New-Object 'int[]' ($w*$h)
  for ($yy = 0; $yy -lt $h; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    $base = $off + ($sy*$w)*$dd
    for ($xx = 0; $xx -lt $w; $xx++) {
      $o = $base + $xx*$dd
      $rgb[$yy*$w+$xx] = (([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o])
    }
  }
  $sheets[$tex] = @{ W=$w; H=$h; Rgb=$rgb }
  return $sheets[$tex]
}

$list = @($Names -split ',' | Where-Object { $_ })
# find max cell size
$cw = 60; $chh = 48
foreach ($n in $list) {
  if (-not $rects.ContainsKey($n)) { continue }
  $im = $rects[$n]
  $w0 = $im.r - $im.l; $h0 = $im.b - $im.t
  if ($w0 -gt $cw) { $cw = $w0 }
  if ($h0 -gt $chh) { $chh = $h0 }
}
$labH = 30
$slotW = $cw*$Zoom + 12
$slotH = $chh*$Zoom + $labH + 8
$colsN = [Math]::Min($Cols, $list.Count)
$rowsN = [int][Math]::Ceiling($list.Count / $colsN)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList (($slotW*$colsN)+8), (($slotH*$rowsN)+8)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,10,10,12))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$fontB = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9, ([System.Drawing.FontStyle]::Bold)
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,225,225,230))

$i = 0
foreach ($n in $list) {
  $cx = ($i % $colsN)*$slotW + 6
  $cy = [int][Math]::Floor($i/$colsN)*$slotH + 6
  if ($rects.ContainsKey($n)) {
    $im = $rects[$n]
    $s = Get-Sheet $im.tex
    for ($yy = $im.t; $yy -lt $im.b; $yy++) {
      for ($xx = $im.l; $xx -lt $im.r; $xx++) {
        $v = $s.Rgb[$yy*$s.W+$xx]
        $col = [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF)
        for ($zy = 0; $zy -lt $Zoom; $zy++) {
          for ($zx = 0; $zx -lt $Zoom; $zx++) {
            $bmp.SetPixel($cx + ($xx-$im.l)*$Zoom + $zx, $cy + ($yy-$im.t)*$Zoom + $zy, $col)
          }
        }
      }
    }
    $g.DrawString($n, $fontB, $brush, $cx, ($cy + ($im.b-$im.t)*$Zoom + 1))
    $g.DrawString(('{0}x{1}' -f ($im.r-$im.l), ($im.b-$im.t)), $font, $brush, $cx, ($cy + ($im.b-$im.t)*$Zoom + 14))
  }
  $i++
}
$g.Dispose()
$outFull = Join-Path $root $Out
$bmp.Save($outFull, [System.Drawing.Imaging.ImageFormat]::Png)
$sz = (Get-Item $outFull).Length
$bmp.Dispose()
'{0} cells -> {1} ({2} KB)' -f $list.Count, $Out, [int]($sz/1024)
