# B07-SciPack.ps1 - back up (once) and pack the rendered science/upgrade cells into
# ukr_sci60.tga and ukr_ui_upg60.tga at the exact rects the MappedImage blocks declare.
param(
  [string]$CellsDir = 'mod\work\ui\render\cells60',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'
$backupDir = 'mod\work\ui\backup'
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null

function Get-MappedRects([string]$Ini, [string]$Texture) {
  $rows = @(); $cur = $null
  foreach ($line in [IO.File]::ReadLines($Ini)) {
    if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ name = $Matches[1]; tex = ''; l = 0; t = 0; r = 0; b = 0 } }
    elseif ($cur -ne $null) {
      if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
      elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $cur.l = [int]$Matches[1]; $cur.t = [int]$Matches[2]; $cur.r = [int]$Matches[3]; $cur.b = [int]$Matches[4]
      }
      elseif ($line -match '^\s*End') { if ($cur.tex -eq $Texture) { $rows += [pscustomobject]@{ name = $cur.name; l = $cur.l; t = $cur.t; r = $cur.r; b = $cur.b } }; $cur = $null }
    }
  }
  return $rows
}
function OldSheetToRgba([byte[]]$b, [int]$w, [int]$h) {
  $out = New-Object byte[] ($w * $h * 4)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $d = ($iy * $w + $x) * 4
      $out[$d] = $b[$o + 2]; $out[$d + 1] = $b[$o + 1]; $out[$d + 2] = $b[$o]; $out[$d + 3] = $b[$o + 3]
    }
  }
  return $out
}
function RgbaToSheetTga([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $hdr = New-Object byte[] 18
  $hdr[2] = 2; $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
  $hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte](($h -shr 8) -band 0xFF)
  $hdr[16] = 32; $hdr[17] = 0x08
  $outb = New-Object byte[] (18 + $w * $h * 4)
  [Array]::Copy($hdr, $outb, 18)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $s = ($iy * $w + $x) * 4
      $d = 18 + ($fy * $w + $x) * 4
      $outb[$d] = $px[$s + 2]; $outb[$d + 1] = $px[$s + 1]; $outb[$d + 2] = $px[$s]; $outb[$d + 3] = 255
    }
  }
  [IO.File]::WriteAllBytes($path, $outb)
}
function ReadCellRgba([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $px = New-Object byte[] ($w * $h * 4)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $d = ($iy * $w + $x) * 4
      $px[$d] = $b[$o + 2]; $px[$d + 1] = $b[$o + 1]; $px[$d + 2] = $b[$o]; $px[$d + 3] = 255
    }
  }
  return @{ px = $px; w = $w; h = $h }
}

# pack one sheet: rects, backup-once, paste, write
function Pack-Sheet([string]$texture, [string]$sheetFile, [string]$bakName, [int]$w, [int]$h, [string]$cellsDir, [string]$suffix) {
  $rects = Get-MappedRects $IniPath $texture
  $bak = Join-Path $backupDir $bakName
  $srcPath = Join-Path $TexDir $sheetFile
  $buf = $null
  if (Test-Path $srcPath) {
    if (-not (Test-Path $bak)) {
      Copy-Item $srcPath $bak -Force
      Write-Host ('backup created: ' + $bak)
    } else {
      Write-Host ('backup preserved: ' + $bak)
    }
    $old = [IO.File]::ReadAllBytes($srcPath)
    $buf = OldSheetToRgba $old $w $h
  } else {
    # sheet does not exist yet (e.g. ukr_sci60.tga was never shipped): start fresh;
    # gutters are never sampled - fill them with dark slate
    Write-Host ($sheetFile + ': no existing sheet - creating fresh')
    $buf = New-Object byte[] ($w * $h * 4)
    for ($i = 0; $i -lt $w * $h; $i++) {
      $buf[$i * 4] = 24; $buf[$i * 4 + 1] = 26; $buf[$i * 4 + 2] = 32; $buf[$i * 4 + 3] = 255
    }
  }
  $pasted = 0
  foreach ($r in $rects) {
    $cellFile = Join-Path $cellsDir ($r.name + $suffix)
    if (-not (Test-Path $cellFile)) { Write-Host ('!! no rendered cell for ' + $r.name); continue }
    $cell = ReadCellRgba $cellFile
    $cw = $r.r - $r.l; $ch = $r.b - $r.t
    if ($cell.w -ne $cw -or $cell.h -ne $ch) { Write-Host ('!! size mismatch ' + $r.name); continue }
    for ($y = 0; $y -lt $ch; $y++) {
      for ($x = 0; $x -lt $cw; $x++) {
        $s = ($y * $cw + $x) * 4
        $d = ((($r.t + $y) * $w) + $r.l + $x) * 4
        $buf[$d] = $cell.px[$s]; $buf[$d + 1] = $cell.px[$s + 1]; $buf[$d + 2] = $cell.px[$s + 2]; $buf[$d + 3] = 255
      }
    }
    $pasted++
  }
  RgbaToSheetTga $buf $w $h (Join-Path $TexDir $sheetFile)
  Write-Host ($sheetFile + ': pasted ' + $pasted + ' / ' + $rects.Count)
}

Pack-Sheet 'ukr_ui_sci60.tga' 'ukr_ui_sci60.tga' 'ukr_ui_sci60_drawn.tga.bak' 512 512 $CellsDir '_60.tga'
Pack-Sheet 'ukr_ui_upg60.tga' 'ukr_ui_upg60.tga' 'ukr_ui_upg60_drawn.tga.bak' 512 512 $CellsDir '_60.tga'
