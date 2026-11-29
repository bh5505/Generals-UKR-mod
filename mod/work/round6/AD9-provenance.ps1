# AD9-provenance.ps1 - prove WHICH portrait cells are generator renders and WHICH are stencil.
# Reads TGA/TGA-sheet cells directly. Never writes an image to stdout, never reads an image
# into an agent's context: emits numbers only.
#   - Per shipped SelectPortrait image: texture, cell rect, cell stats
#   - Cross-compare the 7 individual ukr_port_*.tga against each other AND against the
#     nearest sheet cell, to prove whether the 7 are a different ART LANGUAGE or the same.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex  = Join-Path $root 'mod\uk\Art\Textures'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $div = [int]($bpp / 8)
  $top = [bool](([int]$b[17]) -band 0x20)
  $off = 18 + [int]$b[0]
  $rgb = New-Object byte[] ($w * $h * 3)
  $alp = New-Object byte[] ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    $srow = $off + $sy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $i = $srow + $x * $div
      $d = ($y * $w + $x) * 3
      $rgb[$d]     = $b[$i+2]
      $rgb[$d + 1] = $b[$i+1]
      $rgb[$d + 2] = $b[$i]
      $alp[$y * $w + $x] = if ($div -eq 4) { $b[$i+3] } else { 255 }
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb; A=$alp }
}

# stats over a rect of an image object
function CellStat($img, $x0, $y0, $cw, $ch) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $sumL = 0.0; $n = 0.0; $sumA = 0.0; $opaque = 0.0
  $sumR=0.0;$sumG=0.0;$sumB=0.0
  for ($y = $y0; $y -lt ($y0 + $ch); $y++) {
    for ($x = $x0; $x -lt ($x0 + $cw); $x++) {
      $i = ($y * $img.W + $x) * 3
      $r=[int]$img.RGB[$i]; $g=[int]$img.RGB[$i+1]; $bl=[int]$img.RGB[$i+2]
      $a=[int]$img.A[$y * $img.W + $x]
      [void]$set.Add(($r -shl 16) -bor ($g -shl 8) -bor $bl)
      $L = 0.2126*$r + 0.7152*$g + 0.0722*$bl
      $sumL += $L; $sumR+=$r; $sumG+=$g; $sumB+=$bl; $n++
      $sumA += $a
      if ($a -ge 32) { $opaque++ }
    }
  }
  $meanL = $sumL / $n
  return [pscustomobject]@{
    Colours = $set.Count
    MeanL   = [Math]::Round($meanL,1)
    MeanR   = [Math]::Round($sumR/$n,1)
    MeanG   = [Math]::Round($sumG/$n,1)
    MeanB   = [Math]::Round($sumB/$n,1)
    MeanA   = [Math]::Round($sumA/$n,1)
    OpaquePct = [Math]::Round(100.0*$opaque/$n,1)
    # colour-space volume: how many distinct hues dominate -> generator renders are
    # photographic (continuously shaded), stencils are flat (few large colour fields)
    Hashes  = $set.Count
  }
}

# mean absolute per-channel difference between two same-size rects
function RectDiff($ia,$ax,$ay, $ib,$bx,$by, $cw,$ch) {
  $sum = 0.0; $n = 0.0; $over = 0.0
  for ($y=0; $y -lt $ch; $y++) {
    for ($x=0; $x -lt $cw; $x++) {
      $i = (($ay+$y) * $ia.W + ($ax+$x)) * 3
      $j = (($by+$y) * $ib.W + ($bx+$x)) * 3
      $d = [Math]::Abs([int]$ia.RGB[$i] - [int]$ib.RGB[$j])
      $d += [Math]::Abs([int]$ia.RGB[$i+1] - [int]$ib.RGB[$j+1])
      $d += [Math]::Abs([int]$ia.RGB[$i+2] - [int]$ib.RGB[$j+2])
      $sum += $d / 3.0
      if (($d/3.0) -gt 24) { $over++ }
      $n++
    }
  }
  return [pscustomobject]@{ Mean=[Math]::Round($sum/$n,2); Pct=[Math]::Round(100.0*$over/$n,1) }
}

# ---------------- 1. classify every shipped SelectPortrait texture ----------------
$sheetPath = Join-Path $tex 'ukr_ui_portraits.tga'
$sheet = ReadTgaTop $sheetPath
Write-Output "SHEET ukr_ui_portraits.tga  $($sheet.W)x$($sheet.H)  bytes=$((Get-Item $sheetPath).Length)"

# individual generator files
$indiv = Get-ChildItem $tex -Filter 'ukr_port_*.tga' | Sort-Object Name
$indivStats = @()
foreach ($f in $indiv) {
  $img = ReadTgaTop $f.FullName
  $s = CellStat $img 0 0 $img.W $img.H
  $indivStats += [pscustomobject]@{
    File    = $f.Name
    W       = $img.W
    H       = $img.H
    Bytes   = $f.Length
    Colours = $s.Colours
    MeanL   = $s.MeanL
    MeanA   = $s.MeanA
    Opaque  = $s.OpaquePct
    MeanR   = $s.MeanR; MeanG=$s.MeanG; MeanB=$s.MeanB
  }
}
Write-Output ''
Write-Output '=== 7 INDIVIDUAL ukr_port_*.tga (candidate generator renders) ==='
$indivStats | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

# sheet cells - 120x96 on 124x100 pitch, 8 columns
Write-Output '=== SHEET CELLS (candidate stencils) - first 12 of 30 ==='
$cells = @()
$k = 0
for ($row=0; $row -lt 8; $row++) {
  for ($col=0; $col -lt 8; $col++) {
    $x = $col*124 + 1; $y = $row*100 + 1
    if ($x + 120 -gt $sheet.W -or $y + 96 -gt $sheet.H) { continue }
    $s = CellStat $sheet $x $y 120 96
    $cells += [pscustomobject]@{ Idx=$k; Col=$col; Row=$row; X=$x; Y=$y; Colours=$s.Colours; MeanL=$s.MeanL; MeanA=$s.MeanA; Opaque=$s.OpaquePct }
    $k++
  }
}
Write-Output "total sheet cells probed: $($cells.Count)"
$cells | Select-Object -First 12 | Format-Table -AutoSize | Out-String -Width 200 | Write-Output

Write-Output ''
Write-Output '=== POPULATION SUMMARY (the art-language test) ==='
$iAvgCol = ($indivStats | Measure-Object Colours -Average).Average
$iAvgL   = ($indivStats | Measure-Object MeanL -Average).Average
$iAvgA   = ($indivStats | Measure-Object MeanA -Average).Average
$cAvgCol = ($cells | Measure-Object Colours -Average).Average
$cAvgL   = ($cells | Measure-Object MeanL -Average).Average
$cAvgA   = ($cells | Measure-Object MeanA -Average).Average
Write-Output ("INDIVIDUAL(7) : mean colours={0}  meanL={1}  meanAlpha={2}" -f [Math]::Round($iAvgCol,0), [Math]::Round($iAvgL,1), [Math]::Round($iAvgA,1))
Write-Output ("SHEET CELLS   : mean colours={0}  meanL={1}  meanAlpha={2}" -f [Math]::Round($cAvgCol,0), [Math]::Round($cAvgL,1), [Math]::Round($cAvgA,1))
Write-Output ''
Write-Output ("COLOUR-COUNT RATIO individual/sheet = {0}x" -f [Math]::Round($iAvgCol/$cAvgCol,2))
Write-Output ("ALPHA SHAPE: individuals opaque {0}% vs sheet cells opaque {1}%" -f [Math]::Round((($indivStats|Measure-Object Opaque -Average).Average),1), [Math]::Round((($cells|Measure-Object Opaque -Average).Average),1))

# ---------------- 2. are the 7 mutually consistent? ----------------
Write-Output ''
Write-Output '=== 7-vs-7 cross difference matrix (are the 7 even the same language as EACH OTHER?) ==='
$names = $indivStats | ForEach-Object { $_.File }
$imgs = @{}
foreach ($f in $indiv) { $imgs[$f.Name] = ReadTgaTop $f.FullName }
$hdr = 'FILE'.PadRight(24)
foreach ($n in $names) { $hdr += $n.Replace('ukr_port_','').Replace('.tga','').PadLeft(10) }
Write-Output $hdr
foreach ($a in $names) {
  $line = $a.PadRight(24)
  foreach ($b in $names) {
    if ($a -eq $b) { $line += '     -    '; continue }
    $ia = $imgs[$a]; $ib = $imgs[$b]
    $d = RectDiff $ia 0 0 $ib 0 0 120 96
    $line += ('{0,10}' -f $d.Mean)
  }
  Write-Output $line
}

Write-Output ''
Write-Output '=== 7-vs-SHEET: does any individual equal a sheet cell? (proves duplicate art) ==='
foreach ($f in $indiv) {
  $ia = $imgs[$f.Name]
  $best = $null; $bestD = 999.0
  foreach ($c in $cells) {
    $d = RectDiff $ia 0 0 $sheet $c.X $c.Y 120 96
    if ($d.Mean -lt $bestD) { $bestD = $d.Mean; $best = $c }
  }
  Write-Output ("{0,-26} best sheet cell {1,2} at ({2},{3})  meanDiff={4}" -f $f.Name, $best.Idx, $best.X, $best.Y, $bestD)
}
