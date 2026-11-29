# StencilPack.ps1 - back up (once) and pack the stencil cells into all four shipped sheets at
# the exact MappedImage rects. Like-for-like: sheet names, sizes, pitches unchanged.
param(
  [string]$CellsDir = 'mod\work\ui\render\stencil',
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
      elseif ($line -match '^\s*End') { if ($cur.tex -eq $Texture) { $rows += [pscustomobject]@{ name = $cur.name; l = $cur.l; t = $cur.t; w = ($cur.r - $cur.l); h = ($cur.b - $cur.t) } }; $cur = $null }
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
      $out[$d] = $b[$o + 2]; $out[$d + 1] = $b[$o + 1]; $out[$d + 2] = $b[$o]; $out[$d + 3] = 255
    }
  }
  return $out
}
function RgbaToSheet([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $hdr = New-Object byte[] 18
  $hdr[2] = 2
  $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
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
function ReadCell([string]$path, [int]$ew, [int]$eh) {
  $b = [IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  if ($w -ne $ew -or $h -ne $eh) { throw ('cell ' + $path + ' is ' + $w + 'x' + $h + ', expected ' + $ew + 'x' + $eh) }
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

function Pack-Sheet([string]$texture, [string]$sheetFile, [string]$bakName, [int]$sw, [int]$sh, [int]$ew, [int]$eh) {
  $rects = Get-MappedRects $IniPath $texture
  $src = Join-Path $TexDir $sheetFile
  $bak = Join-Path $backupDir $bakName
  if (Test-Path $src) {
    if (-not (Test-Path $bak)) { Copy-Item $src $bak -Force; Write-Host ('  backup created: ' + $bakName) }
    else { Write-Host ('  backup preserved: ' + $bakName) }
    $buf = OldSheetToRgba ([IO.File]::ReadAllBytes($src)) $sw $sh
  } else {
    Write-Host ('  ' + $sheetFile + ': absent - creating fresh')
    $buf = New-Object byte[] ($sw * $sh * 4)
    for ($i = 0; $i -lt $sw * $sh; $i++) { $buf[$i*4] = 20; $buf[$i*4+1] = 22; $buf[$i*4+2] = 15; $buf[$i*4+3] = 255 }
  }
  $pasted = 0; $missing = @()
  foreach ($r in $rects) {
    $cf = Join-Path $CellsDir ($r.name + ('_' + $ew + '.tga'))
    if (-not (Test-Path $cf)) { $missing += $r.name; continue }
    $cell = ReadCell $cf $ew $eh
    if ($cell.w -ne $r.w -or $cell.h -ne $r.h) { $missing += ($r.name + '(size)'); continue }
    for ($y = 0; $y -lt $r.h; $y++) {
      for ($x = 0; $x -lt $r.w; $x++) {
        $s = ($y * $r.w + $x) * 4
        $d = ((($r.t + $y) * $sw) + $r.l + $x) * 4
        $buf[$d] = $cell.px[$s]; $buf[$d + 1] = $cell.px[$s + 1]; $buf[$d + 2] = $cell.px[$s + 2]; $buf[$d + 3] = 255
      }
    }
    $pasted++
  }
  RgbaToSheet $buf $sw $sh $src
  Write-Host ('  ' + $sheetFile + ': pasted ' + $pasted + ' / ' + $rects.Count)
  if ($missing.Count) { Write-Host ('    NOT PASTED: ' + ($missing -join ', ')) }
}

Write-Host '=== portrait sheet (120x96 cells on a 124x100 pitch, 1024x1024)'
Pack-Sheet 'ukr_ui_portraits.tga' 'ukr_ui_portraits.tga' 'ukr_ui_portraits_drawn.tga.bak' 1024 1024 120 96
Write-Host '=== build-cameo sheet (60x48 cells on 62x50, 512x512)'
Pack-Sheet 'ukr_ui_cameos.tga' 'ukr_ui_cameos.tga' 'ukr_ui_cameos_drawn.tga.bak' 512 512 60 48
Write-Host '=== science sheet (60x48 on 62x50, 512x512)'
Pack-Sheet 'ukr_ui_sci60.tga' 'ukr_ui_sci60.tga' 'ukr_ui_sci60_drawn.tga.bak' 512 512 60 48
Write-Host '=== upgrade sheet (60x48 on 62x50, 512x512)'
Pack-Sheet 'ukr_ui_upg60.tga' 'ukr_ui_upg60.tga' 'ukr_ui_upg60_drawn.tga.bak' 512 512 60 48
