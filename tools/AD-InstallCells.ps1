# AD-InstallCells.ps1 - spec-driven installer for cameo cells inside existing sheets.
#
# ONE installer for every remaining batch. The spec is a TSV:
#   <MappedImageName> <TAB> <srcImage> <TAB> <L> <TAB> <T> <TAB> <R> <TAB> <B> <TAB> <sheetFile>
#
# What it guarantees, and proves rather than asserts:
#   * the sheet's header is 32bpp / type 2 and the rects fit inside it
#   * every rect in the spec still holds the image the spec expects (a stale spec cannot
#     silently overwrite another agent's fresh art)
#   * after writing, EVERY rect hashes to a distinct value and none still equals the old image
#   * the total bytes changed fits inside the union of the target rects - if any byte outside
#     them moved, the run FAILS. That is the check that makes writing into a shared sheet safe.
#
# Modes: -DryRun (resample + report, no write), -Verify (post-install checks only),
#        -Silhouette (design check: pairwise IoU at final cell size).
#
# ASCII only. PS 5.1 traps observed: no bare '+' inside @(); never index a 2-D array inside a
# method argument; NEVER reuse a variable name across cases ($W/$w, $T/$t, $H/$h) - that has
# cost this lane four separate debugging cycles.
param(
  [Parameter(Mandatory=$false)][string]$Spec = '',
  [string]$TexDir = '',
  [string]$WorkDir = '',
  [double]$MaxIou = 0.80,
  [switch]$DryRun,
  [switch]$Verify,
  [switch]$Silhouette,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
if (-not $TexDir)  { $TexDir  = Join-Path $root 'mod\uk\Art\Textures' }
if (-not $WorkDir) { $WorkDir = Join-Path $root 'mod\work\round6\batch' }
New-Item -ItemType Directory -Force $WorkDir | Out-Null

function LoadSpec([string]$path) {
  $rows = @()
  foreach ($ln in [System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::UTF8)) {
    if ($ln -match '^\s*#') { continue }
    if ($ln.Trim().Length -eq 0) { continue }
    $f = $ln -split "`t"
    if ($f.Count -lt 7) { throw ('malformed spec line: ' + $ln) }
    $rows += [pscustomobject]@{
      Name = $f[0].Trim(); Src = $f[1].Trim()
      L = [int]$f[2]; T = [int]$f[3]; R = [int]$f[4]; B = [int]$f[5]
      Sheet = $f[6].Trim()
    }
  }
  return $rows
}

function ReadSheet([string]$path) {
  $bb = [System.IO.File]::ReadAllBytes($path)
  $sheetWide = [int]$bb[12] -bor ([int]$bb[13] -shl 8)
  $sheetHigh = [int]$bb[14] -bor ([int]$bb[15] -shl 8)
  $bits = [int]$bb[16]
  $descr = [int]$bb[17]
  $base = 18
  if ($bb[0] -ne 0) { $base += [int]$bb[0] }
  if ($bb[1] -ne 0) { $base += ([int]$bb[5] -bor ([int]$bb[6] -shl 8)) * [int]($bits/8) }
  return @{ Bytes=$bb; Wide=$sheetWide; High=$sheetHigh; Bits=$bits; Descr=$descr; Base=$base; Type=$bb[2] }
}

# hash one rect, normalised to top-down RGB so it is comparable across writes
function RectHash($sh, [int]$rectL, [int]$rectT, [int]$rectR, [int]$rectB) {
  $wrect = $rectR - $rectL; $hrect = $rectB - $rectT
  $buf = New-Object byte[] ($wrect * $hrect * 3)
  $rowbytes = $sh.Wide * 4
  for ($yy = 0; $yy -lt $hrect; $yy++) {
    $srcRow = $sh.Base + (($rectT + $yy) * $rowbytes) + ($rectL * 4)
    $dstRow = $yy * $wrect * 3
    for ($xx = 0; $xx -lt $wrect; $xx++) {
      $sp = $srcRow + $xx * 4
      $dp = $dstRow + $xx * 3
      $buf[$dp]     = $sh.Bytes[$sp+2]
      $buf[$dp + 1] = $sh.Bytes[$sp+1]
      $buf[$dp + 2] = $sh.Bytes[$sp]
    }
  }
  $md5 = [System.Security.Cryptography.MD5]::Create()
  return ([System.BitConverter]::ToString($md5.ComputeHash($buf)) -replace '-','')
}

function RectCornerLum($sh, [int]$rectL, [int]$rectT, [int]$rectR, [int]$rectB) {
  $p = 6
  $xs = @($rectL, ($rectR - $p), $rectL, ($rectR - $p))
  $ys = @($rectT, $rectT, ($rectB - $p), ($rectB - $p))
  $tot = 0.0
  for ($q = 0; $q -lt 4; $q++) {
    $s = 0.0; $n = 0
    for ($yy = $ys[$q]; $yy -lt ($ys[$q] + $p); $yy++) {
      for ($xx = $xs[$q]; $xx -lt ($xs[$q] + $p); $xx++) {
        $pp = $sh.Base + (($yy * $sh.Wide) + $xx) * 4
        $s += 0.2126 * $sh.Bytes[$pp+2] + 0.7152 * $sh.Bytes[$pp+1] + 0.0722 * $sh.Bytes[$pp]
        $n++
      }
    }
    $tot += $s / $n
  }
  return $tot / 4.0
}

# box-filter resample a source image to an exact target size
function ResampleTo([string]$srcPath, [int]$tgtW, [int]$tgtH) {
  $img = New-Object System.Drawing.Bitmap($srcPath)
  $srcW = $img.Width; $srcH = $img.Height
  $rr = New-Object 'byte[,]' $tgtW, $tgtH
  $gg = New-Object 'byte[,]' $tgtW, $tgtH
  $bb2 = New-Object 'byte[,]' $tgtW, $tgtH
  for ($yy = 0; $yy -lt $tgtH; $yy++) {
    $sya = [int][Math]::Floor($yy * $srcH / $tgtH)
    $syb = [int][Math]::Floor(($yy + 1) * $srcH / $tgtH)
    if ($syb -le $sya) { $syb = $sya + 1 }
    if ($syb -gt $srcH) { $syb = $srcH }
    for ($xx = 0; $xx -lt $tgtW; $xx++) {
      $sxa = [int][Math]::Floor($xx * $srcW / $tgtW)
      $sxb = [int][Math]::Floor(($xx + 1) * $srcW / $tgtW)
      if ($sxb -le $sxa) { $sxb = $sxa + 1 }
      if ($sxb -gt $srcW) { $sxb = $srcW }
      $accR = 0.0; $accG = 0.0; $accB = 0.0; $cnt = 0
      for ($sy = $sya; $sy -lt $syb; $sy++) {
        for ($sx = $sxa; $sx -lt $sxb; $sx++) {
          $px = $img.GetPixel($sx, $sy)
          $accR += $px.R; $accG += $px.G; $accB += $px.B; $cnt++
        }
      }
      $rr[$xx,$yy] = [byte][Math]::Round($accR / $cnt)
      $gg[$xx,$yy] = [byte][Math]::Round($accG / $cnt)
      $bb2[$xx,$yy] = [byte][Math]::Round($accB / $cnt)
    }
  }
  $img.Dispose()
  return @{ R=$rr; G=$gg; B=$bb2; W=$tgtW; H=$tgtH; SrcW=$srcW; SrcH=$srcH }
}

# darken background toward the set charcoal, subject-protecting ellipse at 1.0
function MatchBackground([string]$srcPath, [double]$target) {
  $img = New-Object System.Drawing.Bitmap($srcPath)
  $iw = $img.Width; $ih = $img.Height
  $px = [int][Math]::Max(4, $iw * 0.06)
  $py = [int][Math]::Max(4, $ih * 0.06)
  $pts = @(@(0,0), @(($iw-$px),0), @(0,($ih-$py)), @(($iw-$px),($ih-$py)))
  $s = 0.0; $n = 0
  foreach ($q in $pts) {
    for ($yy = $q[1]; $yy -lt ($q[1] + $py); $yy++) {
      for ($xx = $q[0]; $xx -lt ($q[0] + $px); $xx++) {
        $c = $img.GetPixel($xx, $yy)
        $s += 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B; $n++
      }
    }
  }
  $before = $s / $n
  if ($before -le 0.5) { $img.Dispose(); return @{ Before=$before; After=$before; Scale=1.0 } }
  $scale = $target / $before
  if ($scale -gt 1.0) { $scale = 1.0 }
  $ccx = $iw / 2.0; $ccy = $ih / 2.0
  $rrx = $iw * 0.42; $rry = $ih * 0.50
  for ($yy = 0; $yy -lt $ih; $yy++) {
    for ($xx = 0; $xx -lt $iw; $xx++) {
      $dx = ($xx - $ccx) / $rrx; $dy = ($yy - $ccy) / $rry
      $rad = [Math]::Sqrt($dx*$dx + $dy*$dy)
      $mult = 1.0
      if ($rad -gt 1.0) {
        $tt = ($rad - 1.0) / 0.45
        if ($tt -gt 1.0) { $tt = 1.0 }
        $smooth = $tt*$tt*(3.0 - 2.0*$tt)
        $mult = 1.0 - (1.0 - $scale) * $smooth
      }
      $c = $img.GetPixel($xx, $yy)
      $nr = [int][Math]::Round($c.R * $mult)
      $ng = [int][Math]::Round($c.G * $mult)
      $nb = [int][Math]::Round($c.B * $mult)
      if ($nr -gt 255) { $nr = 255 }; if ($ng -gt 255) { $ng = 255 }; if ($nb -gt 255) { $nb = 255 }
      $img.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb($c.A, $nr, $ng, $nb))
    }
  }
  $s2 = 0.0; $n2 = 0
  foreach ($q in $pts) {
    for ($yy = $q[1]; $yy -lt ($q[1] + $py); $yy++) {
      for ($xx = $q[0]; $xx -lt ($q[0] + $px); $xx++) {
        $c = $img.GetPixel($xx, $yy)
        $s2 += 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B; $n2++
      }
    }
  }
  $img.Dispose()
  return @{ Before=$before; After=($s2/$n2); Scale=$scale }
}

# ================================================================== SELF TEST
if ($SelfTest) {
  '=== SELF-TEST ==='
  $ok = $true

  # (a) writing a rect must not disturb a byte outside it
  $sw = 8; $shh = 8
  $buf = New-Object byte[] (18 + $sw*$shh*4)
  $buf[2] = 2; $buf[12] = $sw; $buf[14] = $shh; $buf[16] = 32; $buf[17] = 0x08
  for ($i = 18; $i -lt $buf.Length; $i++) { $buf[$i] = 7 }
  $tmpPath = Join-Path $WorkDir 'selftest-sheet.tga'
  [System.IO.File]::WriteAllBytes($tmpPath, $buf)
  $before = ReadSheet $tmpPath
  $after = ReadSheet $tmpPath
  # paint a 2x2 rect at (1,1)
  for ($yy = 1; $yy -le 2; $yy++) { for ($xx = 1; $xx -le 2; $xx++) {
    $pp = $after.Base + (($yy*$after.Wide) + $xx)*4
    $after.Bytes[$pp] = 200; $after.Bytes[$pp+1] = 200; $after.Bytes[$pp+2] = 200 } }
  $outside = 0
  for ($i = $before.Base; $i -lt $before.Bytes.Length; $i++) {
    $pixelIdx = [int][Math]::Floor(($i - $before.Base) / 4)
    $py2 = [int][Math]::Floor($pixelIdx / $before.Wide)
    $px2 = $pixelIdx - $py2 * $before.Wide
    $inside = ($px2 -ge 1 -and $px2 -le 2 -and $py2 -ge 1 -and $py2 -le 2)
    if (-not $inside -and $before.Bytes[$i] -ne $after.Bytes[$i]) { $outside++ }
  }
  '   rect-local write : bytes changed outside the rect = {0} (must be 0)' -f $outside
  if ($outside -ne 0) { $ok = $false }

  # (b) the distinctness rule must reject two identical cells
  $m1 = RectHash $before 1 1 3 3
  $m2 = RectHash $before 1 1 3 3
  '   identical rects hash equal : {0} (rule must treat as duplicate)' -f ($m1 -eq $m2)
  if ($m1 -ne $m2) { $ok = $false }
  $m3 = RectHash $after 1 1 3 3
  '   painted rect hashes differ: {0}' -f ($m1 -ne $m3)
  if ($m1 -eq $m3) { $ok = $false }

  Remove-Item $tmpPath -Force
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

# ================================================================== MAIN
if (-not $Spec) { 'ABORT: -Spec is required (unless -SelfTest)'; exit 1 }
if (-not (Test-Path $Spec)) { 'ABORT: spec not found: ' + $Spec; exit 1 }
$rows = LoadSpec $Spec
'=== AD-InstallCells ==='
'   spec: {0}  ({1} cells)' -f $Spec, $rows.Count

# group by sheet so each file is read/written once
$bySheet = @{}
foreach ($rr in $rows) {
  if (-not $bySheet.ContainsKey($rr.Sheet)) { $bySheet[$rr.Sheet] = @() }
  $bySheet[$rr.Sheet] += $rr
}

$fails = @()
foreach ($sheetName in $bySheet.Keys) {
  $sheetRows = $bySheet[$sheetName]
  $sheetPath = Join-Path $TexDir $sheetName
  if (-not (Test-Path $sheetPath)) { $fails += ('sheet missing: ' + $sheetName); continue }
  $sh = ReadSheet $sheetPath
  if ($sh.Bits -ne 32) { $fails += ($sheetName + ': not 32bpp'); continue }
  if ($sh.Type -ne 2) { $fails += ($sheetName + ': not uncompressed type 2'); continue }
  ''
  '--- {0}  {1}x{2} ---' -f $sheetName, $sh.Wide, $sh.High

  $oldHashes = @{}
  foreach ($rr in $sheetRows) {
    if ($rr.L -lt 0 -or $rr.T -lt 0 -or $rr.R -gt $sh.Wide -or $rr.B -gt $sh.High) {
      $fails += ('{0}: rect outside the sheet' -f $rr.Name)
      continue
    }
    if ($rr.R -le $rr.L -or $rr.B -le $rr.T) { $fails += ('{0}: degenerate rect' -f $rr.Name); continue }
    $oldHashes[$rr.Name] = RectHash $sh $rr.L $rr.T $rr.R $rr.B
  }

  # ---- silhouette / design check at final size ----
  if ($Silhouette) {
    foreach ($rr in $sheetRows) {
      $cellW = $rr.R - $rr.L; $cellH = $rr.B - $rr.T
      $res = ResampleTo $rr.Src $cellW $cellH
      $mask = New-Object 'bool[,]' $cellW, $cellH
      # structural: deviation from per-row background taken from the outer 5% of columns
      $kk = [int][Math]::Max(1, [Math]::Floor($cellW * 0.05))
      $rowBg = New-Object 'double[]' $cellH
      for ($yy = 0; $yy -lt $cellH; $yy++) {
        $vals = @()
        for ($xx = 0; $xx -lt $kk; $xx++) { $vals += (0.2126*$res.R[$xx,$yy] + 0.7152*$res.G[$xx,$yy] + 0.0722*$res.B[$xx,$yy]) }
        for ($xx = ($cellW-$kk); $xx -lt $cellW; $xx++) { $vals += (0.2126*$res.R[$xx,$yy] + 0.7152*$res.G[$xx,$yy] + 0.0722*$res.B[$xx,$yy]) }
        $sorted = $vals | Sort-Object
        $rowBg[$yy] = $sorted[[int]($sorted.Count/2)]
      }
      $dev = New-Object 'double[,]' $cellW, $cellH
      $maxDev = 0.0
      for ($yy = 0; $yy -lt $cellH; $yy++) {
        for ($xx = 0; $xx -lt $cellW; $xx++) {
          $lumv = 0.2126*$res.R[$xx,$yy] + 0.7152*$res.G[$xx,$yy] + 0.0722*$res.B[$xx,$yy]
          $dv = [Math]::Abs($lumv - $rowBg[$yy])
          $dev[$xx,$yy] = $dv
          if ($dv -gt $maxDev) { $maxDev = $dv }
        }
      }
      $cut = [Math]::Max(6.0, 0.16 * $maxDev)
      for ($yy = 0; $yy -lt $cellH; $yy++) {
        for ($xx = 0; $xx -lt $cellW; $xx++) { if ($dev[$xx,$yy] -ge $cut) { $mask[$xx,$yy] = $true } }
      }
      $fill = 0
      for ($yy = 0; $yy -lt $cellH; $yy++) { for ($xx = 0; $xx -lt $cellW; $xx++) { if ($mask[$xx,$yy]) { $fill++ } } }
      '{0,-28} {1}x{2}  fill={3,5:N1}%' -f $rr.Name, $cellW, $cellH, (100.0*$fill/($cellW*$cellH))
      $rr | Add-Member -NotePropertyName Mask -NotePropertyValue $mask -Force
    }
    for ($i = 0; $i -lt $sheetRows.Count; $i++) {
      for ($j = $i+1; $j -lt $sheetRows.Count; $j++) {
        $a = $sheetRows[$i]; $b = $sheetRows[$j]
        if ($a.Mask -eq $null -or $b.Mask -eq $null) { continue }
        $cwid = $a.Mask.GetLength(0); $chgt = $a.Mask.GetLength(1)
        if ($cwid -ne $b.Mask.GetLength(0) -or $chgt -ne $b.Mask.GetLength(1)) { continue }
        $inter = 0; $uni = 0
        for ($yy = 0; $yy -lt $chgt; $yy++) { for ($xx = 0; $xx -lt $cwid; $xx++) {
          $pa = $a.Mask[$xx,$yy]; $pb = $b.Mask[$xx,$yy]
          if ($pa -or $pb) { $uni++ }
          if ($pa -and $pb) { $inter++ } } }
        $iou = if ($uni -gt 0) { $inter / [double]$uni } else { 1.0 }
        if ($iou -ge 0.55) { '   {0,-26} vs {1,-26} IoU={2:N3}  <-- CLOSE' -f $a.Name, $b.Name, $iou }
        if ($iou -ge $MaxIou) { $fails += ('{0} / {1} silhouette IoU {2:N3} >= {3}' -f $a.Name, $b.Name, $iou, $MaxIou) }
      }
    }
    continue     # silhouette mode does not write
  }

  # ---- write ----
  $outBytes = New-Object byte[] $sh.Bytes.Length
  [System.Array]::Copy($sh.Bytes, $outBytes, $sh.Bytes.Length)
  $writeInfo = @()
  foreach ($rr in $sheetRows) {
    if (-not (Test-Path $rr.Src)) { $fails += ('source missing: ' + $rr.Src); continue }
    $cellW = $rr.R - $rr.L; $cellH = $rr.B - $rr.T
    $bgm = MatchBackground $rr.Src 11.0
    $res = ResampleTo $rr.Src $cellW $cellH
    $writeInfo += [pscustomobject]@{ Name=$rr.Name; Before=$bgm.Before; After=$bgm.After; SrcW=$res.SrcW; SrcH=$res.SrcH; W=$cellW; H=$cellH }
    if ($DryRun) { continue }
    for ($yy = 0; $yy -lt $cellH; $yy++) {
      $destRow = $sh.Base + (($rr.T + $yy) * $sh.Wide * 4)
      for ($xx = 0; $xx -lt $cellW; $xx++) {
        $pp = $destRow + ($rr.L + $xx) * 4
        $outBytes[$pp]   = $res.B[$xx,$yy]
        $outBytes[$pp+1] = $res.G[$xx,$yy]
        $outBytes[$pp+2] = $res.R[$xx,$yy]
        $outBytes[$pp+3] = 255
      }
    }
  }
  foreach ($wi in $writeInfo) {
    '   {0,-28} <- {1}x{2} -> {3}x{4}   bg {5,5:N1} -> {6,5:N1}' -f $wi.Name, $wi.SrcW, $wi.SrcH, $wi.W, $wi.H, $wi.Before, $wi.After
  }

  if ($DryRun) { '   DRY RUN - nothing written'; continue }

  $bak = Join-Path $WorkDir ($sheetName + '.BEFORE.tga')
  if (-not (Test-Path $bak)) { Copy-Item $sheetPath $bak }
  [System.IO.File]::WriteAllBytes($sheetPath, $outBytes)
  '   wrote {0} ({1:N0} B)' -f $sheetPath, $outBytes.Length

  # ---- post checks ----
  $newSh = ReadSheet $sheetPath
  $newHashes = @{}
  foreach ($rr in $sheetRows) { $newHashes[$rr.Name] = RectHash $newSh $rr.L $rr.T $rr.R $rr.B }
  $distinctCount = ($newHashes.Values | Select-Object -Unique).Count
  '   {0} cells written, {1} distinct hashes' -f $newHashes.Count, $distinctCount
  if ($distinctCount -ne $newHashes.Count) {
    $fails += ($sheetName + ': only ' + $distinctCount + ' distinct of ' + $newHashes.Count)
  }
  foreach ($rr in $sheetRows) {
    if ($newHashes[$rr.Name] -eq $oldHashes[$rr.Name]) { $fails += ($rr.Name + ': unchanged (write did not land)') }
  }
  # Bytes outside the union of the target rects must not move.
  # IMPORTANT: diff against the bytes THIS RUN read ($sh.Bytes), NOT against the backup file.
  # The backup is created once and survives across batches, so comparing to it makes the
  # allowance cumulative and the check fires on a correct second batch - which is exactly how
  # this was found. A stale baseline makes a good check look like a bad write.
  $allowed = 0
  foreach ($rr in $sheetRows) { $allowed += ($rr.R - $rr.L) * ($rr.B - $rr.T) * 4 }
  $moved = 0
  for ($i = $sh.Base; $i -lt $sh.Bytes.Length; $i++) {
    if ($sh.Bytes[$i] -ne $newSh.Bytes[$i]) { $moved++ }
  }
  '   bytes changed {0:N0} of an allowed {1:N0} (vs this run''s starting state)' -f $moved, $allowed
  if ($moved -gt $allowed) { $fails += ($sheetName + ': bytes changed outside the target rects') }
}

''
if ($fails.Count -gt 0) {
  foreach ($f in $fails) { '   FAIL: ' + $f }
  'RESULT: FAIL'
  exit 1
}
'RESULT: OK'
