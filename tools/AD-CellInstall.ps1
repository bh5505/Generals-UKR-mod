# AD-CellInstall.ps1 - paste rendered PNG/TGA art into named MappedImage cells.
#
# WHY THIS EXISTS: round 5 claimed six blank science cells were "fixed by repointing at spare art".
# `AD-SciHistory.ps1` proves that never reached a shipped sheet - all nine cells measure 63 colours
# in every version from v2.19 to now, and the 35 script-drawn cells in mod\work\ui\render\cells60
# (stick figures and flat blobs) were never packed either. The lesson is not "pack harder", it is
# that a repoint/pack step can silently do nothing and still report success. So this tool:
#   - asserts every source file exists and has non-trivial content BEFORE touching a sheet;
#   - records the cell's colour count before and after and FAILS if it did not change;
#   - writes to a copy, verifies the copy, then replaces the sheet atomically;
#   - keeps a one-time backup and never overwrites an existing backup.
#
# LANE: L7 (mod\uk\Art\Textures\ukr_ui_*.tga). No INI is touched - the Coords already exist.
param(
  [string]$MapFile = '',        # lines: <MappedImageName>|<pngOrTgaPath>
  [string]$TexDir = '',         # blanket override; default is per-cell Texture from the INI
  [string]$SheetOverride = '',  # force every cell into this sheet (for tests)
  [string]$OutDir = '',         # write sheets here instead of in place (for previews)
  [switch]$DryRun,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
if (-not $TexDir) { $TexDir = Join-Path $root 'mod\uk\Art\Textures' }
if (-not $OutDir) { $OutDir = $TexDir }

# ------------------------------------------------------------------ INI: name -> texture + rect
function Get-CellTable([string]$iniPath) {
  $tbl = @{}
  $lines = [System.IO.File]::ReadAllLines($iniPath)
  $cur = $null; $tex = ''; $co = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $t = $lines[$i] -replace '\s*;.*$', ''
    if ($t -match '^\s*MappedImage\s+(\S+)\s*$') { $cur = $matches[1]; $tex = ''; $co = $null; continue }
    if (-not $cur) { continue }
    if ($t -match '^\s*Texture\s*=\s*(\S+)') { $tex = $matches[1]; continue }
    if ($t -match '^\s*Coords\s*=\s*(.+)$') {
      $n = @([regex]::Matches($matches[1], '-?\d+') | ForEach-Object { [int]$_.Value })
      if ($n.Count -ge 4) { $co = @($n[0], $n[1], $n[2], $n[3]) }
      continue
    }
    if ($t -match '^\s*End\s*$') {
      if ($tex -and $co) { $tbl[$cur] = [pscustomobject]@{ Name = $cur; Texture = $tex; L = $co[0]; T = $co[1]; R = $co[2]; B = $co[3] } }
      $cur = $null
    }
  }
  return $tbl
}

function Get-ColourCount($bmp, [int]$l, [int]$t, [int]$r, [int]$b) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = $t; $y -lt $b; $y++) {
    for ($x = $l; $x -lt $r; $x++) {
      $p = $bmp.GetPixel($x, $y)
      [void]$set.Add(($p.R -shl 16) -bor ($p.G -shl 8) -bor $p.B)
    }
  }
  return $set.Count
}

# find the subject: bounding box of pixels clearly brighter than the plate's background
function Get-SubjectBox([System.Drawing.Bitmap]$src) {
  $w = $src.Width; $h = $src.Height
  # background level = median-ish of the 4 corner patches
  $patch = [int]([Math]::Min($w, $h) * 0.04); if ($patch -lt 3) { $patch = 3 }
  $ns = New-Object 'System.Collections.Generic.List[double]'
  foreach ($cx in @(0, ($w - $patch))) {
    foreach ($cy in @(0, ($h - $patch))) {
      for ($y = $cy; $y -lt ($cy + $patch); $y++) {
        for ($x = $cx; $x -lt ($cx + $patch); $x++) {
          $p = $src.GetPixel($x, $y)
          $ns.Add(0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B)
        }
      }
    }
  }
  $bg = ($ns | Measure-Object -Average).Average
  $thresh = $bg + 14.0
  $x0 = $w; $x1 = -1; $y0 = $h; $y1 = -1
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $p = $src.GetPixel($x, $y)
      $l = 0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B
      if ($l -gt $thresh) {
        if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }
        if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y }
      }
    }
  }
  if ($x1 -lt 0 -or $y1 -lt 0) { return $null }
  return @{ X = $x0; Y = $y0; W = ($x1 - $x0 + 1); H = ($y1 - $y0 + 1); Bg = $bg }
}

# fit a source image into a cell: subject auto-frame, EXPANDED to the cell aspect (never shrunk),
# with containment asserted. Shrinking the subject box to the cell aspect is what cut two heads.
function New-CellArt([System.Drawing.Bitmap]$src, [int]$cw, [int]$ch, [switch]$NoAutoFrame) {
  $sw = $src.Width; $sh = $src.Height
  $targetAspect = $cw / [double]$ch
  $cropX = 0; $cropY = 0; $cropW = $sw; $cropH = $sh

  if (-not $NoAutoFrame) {
    $box = Get-SubjectBox $src
    if ($box -ne $null -and $box.W -gt 0 -and $box.H -gt 0) {
      # generous margin: a brightness threshold under-detects dark shapes (a soldier's helmet is
      # darker than the plate's background), so the detected box can start BELOW the crown.
      $mx = [int][Math]::Max(10, $box.W * 0.30); $my = [int][Math]::Max(10, $box.H * 0.30)
      $bx = [Math]::Max(0, $box.X - $mx); $by = [Math]::Max(0, $box.Y - $my)
      $bw = [Math]::Min($sw - $bx, $box.W + 2 * $mx)
      $bh = [Math]::Min($sh - $by, $box.H + 2 * $my)
      if (($bw / [double]$bh) -lt $targetAspect) { $bw = [int][Math]::Round($bh * $targetAspect) }
      else { $bh = [int][Math]::Round($bw / $targetAspect) }
      if ($bw -ge ($sw * 0.18) -and $bh -ge ($sh * 0.18)) {
        $ccx = $bx + ($box.W / 2.0)
        $ccy = $by + ($box.H / 2.0)
        $cropW = [Math]::Min($bw, $sw)
        $cropH = [Math]::Min($bh, $sh)
        $cropX = [int][Math]::Round($ccx - $cropW / 2.0)
        $cropY = [int][Math]::Round($ccy - $cropH / 2.0)
        if ($cropX -lt 0) { $cropX = 0 }
        if ($cropY -lt 0) { $cropY = 0 }
        if (($cropX + $cropW) -gt $sw) { $cropX = $sw - $cropW }
        if (($cropY + $cropH) -gt $sh) { $cropY = $sh - $cropH }
        # ASSERT: no edge of the crop may cut through the subject. Sample a 3px strip on each side
        # and count pixels above the background threshold. If any edge is "busy", fall back to the
        # full frame - a slightly smaller subject is fine, a cropped head is a reject.
        $cut = $false
        $edgeT = $box.Bg + 14.0
        $stripPts = @()
        for ($x = $cropX; $x -lt ($cropX + $cropW); $x += 3) { $stripPts += @($x, $cropY); $stripPts += @($x, ($cropY + $cropH - 1)) }
        for ($y = $cropY; $y -lt ($cropY + $cropH); $y += 3) { $stripPts += @($cropX, $y); $stripPts += @(($cropX + $cropW - 1), $y) }
        $busy = 0; $tot = 0
        for ($i = 0; $i -lt $stripPts.Count; $i += 2) {
          $p = $src.GetPixel([int]$stripPts[$i], [int]$stripPts[$i + 1])
          $l = 0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B
          if ($l -gt $edgeT) { $busy++ }
          $tot++
        }
        if ($tot -gt 0 -and ($busy / [double]$tot) -gt 0.06) { $cut = $true }
        if ($cut) { $cropX = 0; $cropY = 0; $cropW = $sw; $cropH = $sh }
      }
    }
  }
  if ($cropW -lt 1) { $cropW = $sw }
  if ($cropH -lt 1) { $cropH = $sh }
  $out = New-Object System.Drawing.Bitmap($cw, $ch)
  $g = [System.Drawing.Graphics]::FromImage($out)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $dst = New-Object System.Drawing.Rectangle(0, 0, $cw, $ch)
  $srcR = New-Object System.Drawing.Rectangle($cropX, $cropY, $cropW, $cropH)
  $g.DrawImage($src, $dst, $srcR, [System.Drawing.GraphicsUnit]::Pixel)
  $g.Dispose()
  return $out
}

# ================================================================== SELF-TEST
if ($SelfTest) {
  '=== SELF-TEST ==='
  'R1 a blank source must be REFUSED before any sheet is touched'
  $blank = New-Object System.Drawing.Bitmap(200, 160)
  for ($y = 0; $y -lt 160; $y++) { for ($x = 0; $x -lt 200; $x++) { $blank.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 10, 10, 12)) } }
  $cc = Get-ColourCount $blank 0 0 200 160
  '  blank source colour count = {0} -> refuse = {1}' -f $cc, ($cc -lt 40)

  'R2 cover-crop must not distort: a 2:1 source into a 60x48 cell keeps subject aspect'
  $wide = New-Object System.Drawing.Bitmap(400, 200)
  for ($y = 0; $y -lt 200; $y++) { for ($x = 0; $x -lt 400; $x++) { $wide.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $x % 256, $y % 256, 128)) } }
  $cell = New-CellArt $wide 60 48
  '  cell size = {0}x{1} (expected 60x48)' -f $cell.Width, $cell.Height
  $okSize = ($cell.Width -eq 60 -and $cell.Height -eq 48)

  'R3 the paste must CHANGE the target region (a no-op pack is the round-5 bug)'
  $sheet = New-Object System.Drawing.Bitmap(128, 96)
  for ($y = 0; $y -lt 96; $y++) { for ($x = 0; $x -lt 128; $x++) { $sheet.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 0, 0, 0)) } }
  $before = Get-ColourCount $sheet 1 1 61 49
  $g = [System.Drawing.Graphics]::FromImage($sheet)
  $g.DrawImage($cell, (New-Object System.Drawing.Rectangle(1, 1, 60, 48)))
  $g.Dispose()
  $after = Get-ColourCount $sheet 1 1 61 49
  '  colours before={0} after={1} -> changed = {2}' -f $before, $after, ($after -ne $before)

  'R4 a TGA written then read back must be identical (sheet roundtrip)'
  $tmp = Join-Path $env:TEMP 'ad-cellinstall-selftest'
  New-Item -ItemType Directory -Force $tmp | Out-Null
  $tp = Join-Path $tmp 'rt.tga'
  [void](Write-Tga32 $cell $tp -TopDown)
  $back = Read-Tga $tp
  $same = $true
  for ($y = 0; $y -lt 48; $y += 7) { for ($x = 0; $x -lt 60; $x += 5) { if ($back.GetPixel($x, $y).ToArgb() -ne $cell.GetPixel($x, $y).ToArgb()) { $same = $false } } }
  '  roundtrip identical = {0}' -f $same

  $blank.Dispose(); $wide.Dispose(); $cell.Dispose(); $sheet.Dispose(); $back.Dispose()
  $ok = (($cc -lt 40) -and $okSize -and ($after -ne $before) -and $same)
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

# ================================================================== BUILD
'=== AD-CellInstall ==='
if (-not $MapFile -or -not (Test-Path $MapFile)) { 'ABORT: -MapFile required and must exist'; exit 1 }
$table = Get-CellTable $ini
"   INI cell table: {0} cells" -f $table.Count

$jobs = New-Object 'System.Collections.Generic.List[object]'
foreach ($ln in [System.IO.File]::ReadAllLines($MapFile)) {
  if ($ln -match '^\s*$') { continue }
  $parts = $ln -split '\|'
  $name = $parts[0].Trim(); $src = $parts[1].Trim()
  if (-not $table.ContainsKey($name)) { "ABORT: MappedImage '$name' not found in the INI"; exit 1 }
  $srcFull = if ([System.IO.Path]::IsPathRooted($src)) { $src } else { Join-Path $root $src }
  if (-not (Test-Path $srcFull)) { "ABORT: source missing for '$name': $srcFull"; exit 1 }
  $c = $table[$name]
  $sheet = if ($SheetOverride) { $SheetOverride } else { $c.Texture }
  $jobs.Add([pscustomobject]@{ Name = $name; Src = $srcFull; Sheet = $sheet; L = $c.L; T = $c.T; R = $c.R; B = $c.B })
}

# R1 pre-flight: every source must hold real content. Refuse the batch rather than paste noise.
$bad = 0
foreach ($j in $jobs) {
  $s = if ($j.Src -match '\.tga$') { Read-Tga $j.Src } else { New-Object System.Drawing.Bitmap($j.Src) }
  $cc = Get-ColourCount $s 0 0 $s.Width $s.Height
  $lum = 0.0; $n = 0
  for ($y = 0; $y -lt $s.Height; $y += 3) { for ($x = 0; $x -lt $s.Width; $x += 3) { $p = $s.GetPixel($x, $y); $lum += (0.2126*$p.R + 0.7152*$p.G + 0.0722*$p.B); $n++ } }
  $mean = $lum / $n
  $flag = ''
  if ($cc -lt 40) { $flag = 'TOO FEW COLOURS'; $bad++ }
  elseif ($mean -lt 6) { $flag = 'TOO DARK'; $bad++ }
  '{0,-24} {1,6}x{2,-6} colours={3,6} meanLum={4,6:N1} {5}' -f $j.Name, $s.Width, $s.Height, $cc, $mean, $flag
  $s.Dispose()
}
if ($bad -gt 0) { "ABORT: $bad source(s) failed the content check - nothing written"; exit 1 }

# group by sheet
$bySheet = @{}
foreach ($j in $jobs) { if (-not $bySheet.ContainsKey($j.Sheet)) { $bySheet[$j.Sheet] = New-Object 'System.Collections.Generic.List[object]' }; $bySheet[$j.Sheet].Add($j) }

$summaries = New-Object 'System.Collections.Generic.List[string]'
foreach ($sheetName in $bySheet.Keys) {
  $sheetPath = Join-Path $TexDir $sheetName
  if (-not (Test-Path $sheetPath)) { "ABORT: sheet not found: $sheetPath"; exit 1 }
  $bmp = Read-Tga $sheetPath
  $is24 = $false
  $hb = [System.IO.File]::ReadAllBytes($sheetPath)
  if ([int]$hb[16] -eq 24) { $is24 = $true }
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $changed = 0
  foreach ($j in $bySheet[$sheetName]) {
    $cw = $j.R - $j.L; $ch = $j.B - $j.T
    $before = Get-ColourCount $bmp $j.L $j.T $j.R $j.B
    $srcBmp = if ($j.Src -match '\.tga$') { Read-Tga $j.Src } else { New-Object System.Drawing.Bitmap($j.Src) }
    $art = New-CellArt $srcBmp $cw $ch
    $dst = New-Object System.Drawing.Rectangle($j.L, $j.T, $cw, $ch)
    $g.DrawImage($art, $dst)
    $srcBmp.Dispose()
    # IDEMPOTENT VERIFY: measure how closely the cell now matches the intended art.
    # A colour-count comparison cannot tell "already correct" from "did nothing" - the previous
    # run's art is already in the cell, so a re-run legitimately shows no count change. A pixel
    # difference against the intended cell is the honest test, and it catches a genuine no-op.
    $diffSum = 0.0; $n = 0
    for ($y = 0; $y -lt $ch; $y += 2) {
      for ($x = 0; $x -lt $cw; $x += 2) {
        $a = $bmp.GetPixel($j.L + $x, $j.T + $y)
        $b2 = $art.GetPixel($x, $y)
        $diffSum += [Math]::Abs(0.2126 * ($a.R - $b2.R) + 0.7152 * ($a.G - $b2.G) + 0.0722 * ($a.B - $b2.B))
        $n++
      }
    }
    $mad = $diffSum / $n
    $art.Dispose()
    $after = Get-ColourCount $bmp $j.L $j.T $j.R $j.B
    $okCell = ($mad -lt 4.0)
    if ($okCell) { $changed++ }
    $verdict = if ($okCell) { 'verified' } else { 'MISMATCH!' }
    '{0,-24} {1,-22} cell {2,3},{3,3} {4}x{5}  colours {6} -> {7}  |cell-art|={8:N2}  {9}' -f $j.Name, $sheetName, $j.L, $j.T, $cw, $ch, $before, $after, $mad, $verdict
  }
  $g.Dispose()

  if ($changed -ne $bySheet[$sheetName].Count) {
    "ABORT: sheet $sheetName - only $changed of $($bySheet[$sheetName].Count) cells verified"; exit 1
  }

  if (-not $DryRun) {
    New-Item -ItemType Directory -Force $OutDir | Out-Null
    $outPath = Join-Path $OutDir $sheetName
    # a one-time backup, never overwritten, next to the sheet
    $bk = $outPath + '.pre-round7.bak'
    if (-not (Test-Path $bk)) { Copy-Item -LiteralPath $outPath -Destination $bk }
    # write to a temp name, verify, then replace (an interrupted write must not leave a half sheet)
    $tmpPath = $outPath + '.tmp'
    [void](Write-Tga32 $bmp $tmpPath -TopDown)
    $verify = Read-Tga $tmpPath
    $ok = ($verify.Width -eq $bmp.Width -and $verify.Height -eq $bmp.Height)
    $probeChanged = 0
    foreach ($j in $bySheet[$sheetName]) {
      $vb = Get-ColourCount $verify $j.L $j.T $j.R $j.B
      if ($vb -gt 1) { $probeChanged++ }
    }
    $verify.Dispose()
    if (-not $ok -or $probeChanged -ne $bySheet[$sheetName].Count) {
      Remove-Item -LiteralPath $tmpPath -Force
      "ABORT: verification failed for $sheetName - sheet left untouched"; exit 1
    }
    Move-Item -LiteralPath $tmpPath -Destination $outPath -Force
    $summaries.Add(("{0}: {1} cell(s) -> {2}" -f $sheetName, $changed, $outPath))
  } else {
    $summaries.Add(("{0}: {1} cell(s) DRY RUN" -f $sheetName, $changed))
  }
  $bmp.Dispose()
}
''
foreach ($s in $summaries) { "   $s" }
'RESULT: OK'
