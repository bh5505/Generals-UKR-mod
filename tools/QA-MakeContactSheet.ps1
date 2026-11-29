# QA-MakeContactSheet.ps1 - tile several small TGAs/PNGs into ONE labelled PNG for visual review.
#
# WHY THIS EXISTS
#   CAPTURE-PROTOCOL and AGENTS.md forbid reading a directory of images or a full screenshot into
#   an agent's context (a 33.6 MB incident killed an agent). But "three different portraits" and
#   "the emblem is an emblem" are claims that only an eye can settle. The honest middle is:
#   ONE file, small, upscaled so a 48x48 face is legible, with each cell labelled.
#
# WHAT IT DOES NOT PROVE
#   Nothing on its own. It is a viewing aid. The measurement is QA-PortraitDistinct.ps1; this only
#   lets a human/agent confirm that DISTINCT pixels are also DISTINCT THINGS.
#
# Pure ASCII.

param(
  [string[]]$Src = @(),        # paths, in draw order
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\qa\captures\qa-contacts.png',
  [int]$Scale = 3,
  [int]$Cols = 0,              # 0 = one row
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$Src = @($Src | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # AGENTS.md trap 7

Add-Type -AssemblyName System.Drawing

function Load-Any {
  param([string]$Path)
  if (-not (Test-Path $Path)) { throw "no such file: $Path" }
  $ext = [System.IO.Path]::GetExtension($Path).ToLower()
  if ($ext -eq '.png') {
    return New-Object System.Drawing.Bitmap($Path)
  }
  $b = [System.IO.File]::ReadAllBytes($Path)
  $idLen = [int]$b[0]; $type = [int]$b[2]; $bpp = [int]$b[16]; $desc = [int]$b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($type -ne 2) { throw ("unsupported TGA type {0} in {1}" -f $type, $Path) }
  $div = [int]($bpp / 8)
  $off = 18 + $idLen
  $originTop = [bool]($desc -band 0x20)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $fy = if ($originTop) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($fy * $w + $x) * $div
      $bb = [int]$b[$o]; $gg = [int]$b[$o + 1]; $rr = [int]$b[$o + 2]
      $aa = if ($div -eq 4) { [int]$b[$o + 3] } else { 255 }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($aa, $rr, $gg, $bb))
    }
  }
  return $bmp
}

function Invoke-Sheet {
  param([string[]]$Files, [string]$OutPath, [int]$Sc, [int]$NCols)
  $imgs = @()
  foreach ($f in $Files) { $imgs += ,(Load-Any $f) }
  $cw = [int](($imgs | ForEach-Object { $_.Width } | Measure-Object -Maximum).Maximum)
  $ch = [int](($imgs | ForEach-Object { $_.Height } | Measure-Object -Maximum).Maximum)
  $cols = if ($NCols -gt 0) { $NCols } else { $imgs.Count }
  $rows = [int][Math]::Ceiling($imgs.Count / $cols)
  $labH = 26
  $cellW = $cw * $Sc + 8
  $cellH = $ch * $Sc + 8 + $labH
  $W = $cellW * $cols; $H = $cellH * $rows

  $sheet = New-Object System.Drawing.Bitmap($W, $H)
  $g = [System.Drawing.Graphics]::FromImage($sheet)
  $g.Clear([System.Drawing.Color]::FromArgb(255, 24, 24, 28))
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $font = New-Object System.Drawing.Font('Consolas', 11)

  for ($i = 0; $i -lt $imgs.Count; $i++) {
    $cx = ($i % $cols) * $cellW + 4
    $cy = [int][Math]::Floor($i / $cols) * $cellH + 4
    # checkerboard so transparent pixels are visible as transparent, not as black
    for ($by = 0; $by -lt $ch * $Sc; $by += 8) {
      for ($bx = 0; $bx -lt $cw * $Sc; $bx += 8) {
        $c = if ((([int]($bx / 8) + [int]($by / 8)) % 2) -eq 0) { 60 } else { 40 }
        $g.FillRectangle((New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, $c, $c, $c))), ($cx + $bx), ($cy + $by), 8, 8)
      }
    }
    $g.DrawImage($imgs[$i], $cx, $cy, $imgs[$i].Width * $Sc, $imgs[$i].Height * $Sc)
    $nm = Split-Path -Leaf $Files[$i]
    if ($nm.Length -gt 30) { $nm = $nm.Substring(0, 30) }
    $g.DrawString(("{0}  {1}x{2}" -f $nm, $imgs[$i].Width, $imgs[$i].Height), $font, [System.Drawing.Brushes]::White, $cx, ($cy + $ch * $Sc + 4))
  }
  $g.Dispose()
  $dir = Split-Path -Parent $OutPath
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  $sheet.Save($OutPath, [System.Drawing.Imaging.ImageFormat]::Png)
  $sheet.Dispose()
  return $OutPath
}

if ($SelfTest) {
  # Prove the sheet is actually composed: build one from 2 known-different textures, then assert
  # the output exists, is non-trivial in size, and contains MORE THAN ONE distinct colour region
  # per cell (i.e. it did not silently produce one flat rectangle).
  $d = Join-Path (Split-Path -Parent $PSScriptRoot) 'mod\uk\Art\Textures'
  $a = Join-Path $d 'ZelenskyPortrait_48.tga'
  $b = Join-Path $d 'HromPortrait_48.tga'
  foreach ($p in @($a, $b)) { if (-not (Test-Path $p)) { Write-Host "SELFTEST ERROR missing $p"; exit 2 } }
  $tmp = Join-Path $env:TEMP 'qa-contactsheet-selftest.png'
  [void](Invoke-Sheet -Files @($a, $b) -OutPath $tmp -Sc 2 -NCols 2)
  $bm = New-Object System.Drawing.Bitmap($tmp)
  # NOTE: do NOT name this $cols - PowerShell is case-insensitive, so $cols IS the [int]$Cols
  # parameter, and assigning a hashtable to it throws "cannot convert Hashtable to Int32".
  # That is exactly the class of silent-rename bug this project keeps hitting.
  $seen = @{}
  for ($y = 0; $y -lt $bm.Height; $y += 2) { for ($x = 0; $x -lt $bm.Width; $x += 2) { $seen[$bm.GetPixel($x, $y).ToArgb()] = 1 } }
  $n = $seen.Count
  # The meaningful assertion: the two cells must NOT be the same picture. A sheet that laid both
  # images on top of each other, or drew only the first, would still produce a big colourful PNG.
  $left = 0.0; $right = 0.0; $mad = 0.0; $cnt = 0
  # Compare the two HALVES of the sheet. Off-by-a-few pixels of label padding is irrelevant to
  # whether the two cells hold two different pictures.
  $half = [int]($bm.Width / 2)
  for ($y = 4; $y -lt ($bm.Height - 30); $y += 2) {
    for ($x = 0; $x -lt $half; $x += 2) {
      $p1 = $bm.GetPixel($x, $y); $p2 = $bm.GetPixel(($x + $half), $y)
      $l1 = 0.299 * $p1.R + 0.587 * $p1.G + 0.114 * $p1.B
      $l2 = 0.299 * $p2.R + 0.587 * $p2.G + 0.114 * $p2.B
      $mad += [Math]::Abs($l1 - $l2); $cnt++; $left += $l1; $right += $l2
    }
  }
  $mad = if ($cnt -gt 0) { $mad / $cnt } else { 0 }
  $w = $bm.Width; $h = $bm.Height
  $bm.Dispose()
  Write-Host ("sheet {0}x{1} bytes={2} distinctColours={3} cellMAD={4:N2}" -f $w, $h, (Get-Item $tmp).Length, $n, $mad)
  if ($w -lt 100 -or $h -lt 60) { Write-Host 'SELFTEST RESULT: FAIL - sheet is too small to be a composite'; exit 1 }
  if ($n -lt 50) { Write-Host 'SELFTEST RESULT: FAIL - sheet is nearly flat; cells were not drawn'; exit 1 }
  if ($mad -lt 6.0) { Write-Host 'SELFTEST RESULT: FAIL - the two cells are the same picture; placement is wrong'; exit 1 }
  Remove-Item $tmp -Force -ErrorAction SilentlyContinue
  Write-Host ("SELFTEST RESULT: PASS - composite built, {0} distinct colours, two DIFFERENT cells at distinct positions" -f $n)
  exit 0
}

if ($Src.Count -eq 0) { Write-Host 'usage: -SelfTest | -Src a.tga,b.tga -Out x.png -Scale 3'; exit 2 }
$p = Invoke-Sheet -Files $Src -OutPath $Out -Sc $Scale -NCols $Cols
$fi = Get-Item $p
Write-Host ("wrote {0}  {1:N0} bytes" -f $p, $fi.Length)
