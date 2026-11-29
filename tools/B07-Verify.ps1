# B07-Verify.ps1 - per-cell numeric QA on the two rendered sheets:
#   1. distinctness: pairwise grayscale correlation of all cells (adjacent must be < 0.9)
#   2. readability: mean Sobel edge magnitude per cell vs 10 retail building cameos
#   3. before/after correlation vs the drawn backups
param(
  [string]$TexDir = 'mod\uk\Art\Textures',
  [string]$BaseDir = 'mod\work\ui\base',
  [string]$Manifest = 'mod\work\ui\manifest.tsv'
)
$ErrorActionPreference = 'Stop'

function ReadSheet([string]$path, [int]$w, [int]$h) {
  $b = [IO.File]::ReadAllBytes($path)
  $tw = [int]$b[12] + 256 * [int]$b[13]; $th = [int]$b[14] + 256 * [int]$b[15]
  if ($tw -ne $w -or $th -ne $h) { throw ('unexpected size ' + $tw + 'x' + $th + ' in ' + $path) }
  $lum = New-Object double[] ($w * $h)
  $rgb = New-Object byte[] ($w * $h * 3)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $d = $iy * $w + $x
      $rgb[$d * 3] = $b[$o + 2]; $rgb[$d * 3 + 1] = $b[$o + 1]; $rgb[$d * 3 + 2] = $b[$o]
      $lum[$d] = 0.299 * $b[$o + 2] + 0.587 * $b[$o + 1] + 0.114 * $b[$o]
    }
  }
  return @{ lum = $lum; rgb = $rgb; w = $w; h = $h }
}

function CellLum([double[]]$lum, [int]$sheetW, [int]$l, [int]$t, [int]$w, [int]$h) {
  $out = New-Object double[] ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) { $out[$y * $w + $x] = $lum[(($t + $y) * $sheetW) + $l + $x] }
  }
  return $out
}

function DownsampleGray([double[]]$g, [int]$w, [int]$h, [int]$tw) {
  $th = [int]($h * $tw / $w)
  $out = New-Object double[] ($tw * $th)
  $sx = $w / [double]$tw; $sy = $h / [double]$th
  for ($y = 0; $y -lt $th; $y++) {
    for ($x = 0; $x -lt $tw; $x++) {
      $x0 = [int]($x * $sx); $x1 = [Math]::Min($w - 1, [int](($x + 1) * $sx) - 1)
      $y0 = [int]($y * $sy); $y1 = [Math]::Min($h - 1, [int](($y + 1) * $sy) - 1)
      $s = 0.0; $n = 0
      for ($yy = $y0; $yy -le $y1; $yy++) { for ($xx = $x0; $xx -le $x1; $xx++) { $s += $g[$yy * $w + $xx]; $n++ } }
      $out[$y * $tw + $x] = $s / $n
    }
  }
  return @{ g = $out; w = $tw; h = $th }
}

function Corr([double[]]$a, [double[]]$b) {
  $n = $a.Length
  $ma = 0.0; $mb = 0.0
  for ($i = 0; $i -lt $n; $i++) { $ma += $a[$i]; $mb += $b[$i] }
  $ma /= $n; $mb /= $n
  $num = 0.0; $da = 0.0; $db = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $va = $a[$i] - $ma; $vb = $b[$i] - $mb
    $num += $va * $vb; $da += $va * $va; $db += $vb * $vb
  }
  $den = [Math]::Sqrt($da * $db)
  if ($den -lt 1e-9) { return 0.0 }
  return $num / $den
}

function EdgeMag([double[]]$g, [int]$w, [int]$h) {
  $sum = 0.0; $n = 0
  for ($y = 1; $y -lt $h - 1; $y++) {
    for ($x = 1; $x -lt $w - 1; $x++) {
      $gx = -$g[($y-1)*$w+$x-1] - 2*$g[$y*$w+$x-1] - $g[($y+1)*$w+$x-1] + $g[($y-1)*$w+$x+1] + 2*$g[$y*$w+$x+1] + $g[($y+1)*$w+$x+1]
      $gy = -$g[($y-1)*$w+$x-1] - 2*$g[($y-1)*$w+$x] - $g[($y-1)*$w+$x+1] + $g[($y+1)*$w+$x-1] + 2*$g[($y+1)*$w+$x] + $g[($y+1)*$w+$x+1]
      $sum += [Math]::Sqrt($gx*$gx + $gy*$gy); $n++
    }
  }
  return $sum / $n
}

# strong-edge contrast: mean gradient magnitude over pixels where it exceeds 40
# (the object/background boundary band - the readability criterion)
function StrongEdge([double[]]$g, [int]$w, [int]$h) {
  $sum = 0.0; $n = 0
  for ($y = 1; $y -lt $h - 1; $y++) {
    for ($x = 1; $x -lt $w - 1; $x++) {
      $gx = -$g[($y-1)*$w+$x-1] - 2*$g[$y*$w+$x-1] - $g[($y+1)*$w+$x-1] + $g[($y-1)*$w+$x+1] + 2*$g[$y*$w+$x+1] + $g[($y+1)*$w+$x+1]
      $gy = -$g[($y-1)*$w+$x-1] - 2*$g[($y-1)*$w+$x] - $g[($y-1)*$w+$x+1] + $g[($y+1)*$w+$x-1] + 2*$g[($y+1)*$w+$x] + $g[($y+1)*$w+$x+1]
      $m = [Math]::Sqrt($gx*$gx + $gy*$gy)
      if ($m -gt 40.0) { $sum += $m; $n++ }
    }
  }
  if ($n -eq 0) { return 0 }
  return $sum / $n
}

# ---------- parse rects from the INI ----------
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

$portRects = Get-MappedRects 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' 'ukr_ui_portraits.tga'
$cameoRects = Get-MappedRects 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' 'ukr_ui_cameos.tga'
$sciRects = Get-MappedRects 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' 'ukr_ui_sci60.tga'
$upgRects = Get-MappedRects 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' 'ukr_ui_upg60.tga'
$newPort = ReadSheet (Join-Path $TexDir 'ukr_ui_portraits.tga') 1024 1024
$newCameo = ReadSheet (Join-Path $TexDir 'ukr_ui_cameos.tga') 512 512
$oldPort = ReadSheet 'mod\work\ui\backup\ukr_ui_portraits_drawn.tga.bak' 1024 1024
$oldCameo = ReadSheet 'mod\work\ui\backup\ukr_ui_cameos_drawn.tga.bak' 512 512
$oldSci = ReadSheet 'mod\work\ui\backup\ukr_ui_sci60_drawn.tga.bak' 512 512
$oldUpg = ReadSheet 'mod\work\ui\backup\ukr_ui_upg60_drawn.tga.bak' 512 512
$newSci = ReadSheet (Join-Path $TexDir 'ukr_ui_sci60.tga') 512 512
$newUpg = ReadSheet (Join-Path $TexDir 'ukr_ui_upg60.tga') 512 512

# ---------- 1. distinctness: all-pairs correlation on the cameo sheet (60x48 cells) ----------
$cells = @()
foreach ($r in $cameoRects) {
  $g = CellLum $newCameo.lum 512 $r.l $r.t $r.w $r.h
  $d = DownsampleGray $g $r.w $r.h 15
  $cells += @{ name = $r.name; g = $d.g }
}
$maxCorr = 0.0; $maxPair = ''
$corrRows = New-Object System.Collections.ArrayList
for ($i = 0; $i -lt $cells.Count; $i++) {
  for ($j = $i + 1; $j -lt $cells.Count; $j++) {
    $c = Corr $cells[$i].g $cells[$j].g
    [void]$corrRows.Add([pscustomobject]@{ a = $cells[$i].name; b = $cells[$j].name; corr = [Math]::Round($c, 3) })
    if ($c -gt $maxCorr) { $maxCorr = $c; $maxPair = $cells[$i].name + ' vs ' + $cells[$j].name }
  }
}
Write-Host ('=== distinctness: cameo sheet, ' + $cells.Count + ' cells, ' + $corrRows.Count + ' pairs')
Write-Host ('max pairwise correlation: ' + [Math]::Round($maxCorr, 3) + ' (' + $maxPair + ')')
$over = $corrRows | Where-Object { $_.corr -ge 0.9 }
Write-Host ('pairs >= 0.9: ' + $over.Count)
$corrRows | Sort-Object corr -Descending | Select-Object -First 10 | ForEach-Object { Write-Host ('   {0}  {1} vs {2}' -f $_.corr, $_.a, $_.b) }

# portraits sheet distinctness (37 cells)
$pcells = @()
foreach ($r in $portRects) {
  $g = CellLum $newPort.lum 1024 $r.l $r.t $r.w $r.h
  $d = DownsampleGray $g $r.w $r.h 15
  $pcells += @{ name = $r.name; g = $d.g }
}
$pmax = 0.0; $pmaxPair = ''
for ($i = 0; $i -lt $pcells.Count; $i++) {
  for ($j = $i + 1; $j -lt $pcells.Count; $j++) {
    $c = Corr $pcells[$i].g $pcells[$j].g
    if ($c -gt $pmax) { $pmax = $c; $pmaxPair = $pcells[$i].name + ' vs ' + $pcells[$j].name }
  }
}
Write-Host ('portrait sheet max pairwise correlation: ' + [Math]::Round($pmax, 3) + ' (' + $pmaxPair + ')')

# sci60 + upg60 sheets: distinctness + whole-cell Sobel + boundary contrast
foreach ($set in @(@{ name = 'sci60'; rects = $sciRects; sheet = $newSci; old = $oldSci }, @{ name = 'upg60'; rects = $upgRects; sheet = $newUpg; old = $oldUpg })) {
  $sc = @()
  foreach ($r in $set.rects) {
    $g = CellLum $set.sheet.lum 512 $r.l $r.t $r.w $r.h
    $d = DownsampleGray $g $r.w $r.h 15
    $sc += @{ name = $r.name; g = $d.g }
  }
  $smax = 0.0; $smaxPair = ''
  for ($i = 0; $i -lt $sc.Count; $i++) {
    for ($j = $i + 1; $j -lt $sc.Count; $j++) {
      $c = Corr $sc[$i].g $sc[$j].g
      if ($c -gt $smax) { $smax = $c; $smaxPair = $sc[$i].name + ' vs ' + $sc[$j].name }
    }
  }
  Write-Host ($set.name + ' sheet: ' + $sc.Count + ' cells, max pairwise correlation: ' + [Math]::Round($smax, 3) + ' (' + $smaxPair + ')')
  $sobeled = @()
  foreach ($r in $set.rects) {
    $g = CellLum $set.sheet.lum 512 $r.l $r.t $r.w $r.h
    $sobeled += [pscustomobject]@{ name = $r.name; sob = [Math]::Round((EdgeMag $g $r.w $r.h), 1); se = [Math]::Round((StrongEdge $g $r.w $r.h), 1) }
  }
  $meanSob = ($sobeled | Measure-Object sob -Average).Average
  $meanSe = ($sobeled | Measure-Object se -Average).Average
  Write-Host ($set.name + ' whole-cell Sobel mean = ' + [Math]::Round($meanSob, 1) + ' (target >= 180)   boundary-band contrast mean = ' + [Math]::Round($meanSe, 1) + ' (target >= 280)')
  $sobeled | Sort-Object sob | Select-Object -First 5 | ForEach-Object { Write-Host ('   {0,-24} sob={1} boundary={2}' -f $_.name, $_.sob, $_.se) }
}

# ---------- 2. edge readability vs retail ----------
Write-Host '=== edge readability (mean Sobel magnitude per 60x48 cell)'
$mine = @()
foreach ($r in $cameoRects) {
  $g = CellLum $newCameo.lum 512 $r.l $r.t $r.w $r.h
  $mine += [pscustomobject]@{ name = $r.name; edge = [Math]::Round((EdgeMag $g $r.w $r.h), 1) }
}
$retail = @()
foreach ($line in [IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  $nm = $p[0]; $tex = $p[1]
  # the 10 retail BUILDING/UNIT cameos to compare against
  if ($nm -notmatch '^(SAACommand|SAArtillery|SUBarracks|SUArmsDealer|SUPalace|SUBlackMarket|SUSupplyCenter|SUTunnel|SUStinger|SUWorker)$') { continue }
  $f = Join-Path $BaseDir $tex
  if (-not (Test-Path $f)) { continue }
  $t = ReadSheet $f 512 512
  $l = [int]$p[4]; $t0 = [int]$p[5]; $w = [int]$p[8]; $h = [int]$p[9]
  $g = CellLum $t.lum 512 $l $t0 $w $h
  $retail += [pscustomobject]@{ name = $nm; edge = [Math]::Round((EdgeMag $g $w $h), 1) }
}
$mineMean = ($mine | Measure-Object edge -Average).Average
$mineIdent = $mine | Where-Object { $_.name -match '^Ukr(SUWorker|SURebel|SURPG|SUTerrorist|SUAngryMob|SUHijacker|SUSaboteur|SUScorpion|SUTechnical|SUQuadCannon|SUMarauder|SUBombTruck|SUScudLauncher)$' }
$mineIdentMean = ($mineIdent | Measure-Object edge -Average).Average
$retailMean = ($retail | Measure-Object edge -Average).Average
Write-Host ('retail building cameos (10): mean edge = ' + [Math]::Round($retailMean, 1))
$retail | ForEach-Object { Write-Host ('   {0,-16} {1}' -f $_.name, $_.edge) }
Write-Host ('our rendered identity cameos (13): mean edge = ' + [Math]::Round($mineIdentMean, 1))
$mineIdent | ForEach-Object { Write-Host ('   {0,-20} {1}' -f $_.name, $_.edge) }

# strong-edge contrast is defined above with EdgeMag
$mineStrong = @()
foreach ($r in ($cameoRects | Where-Object { $_.name -match '^Ukr(SUWorker|SURebel|SURPG|SUTerrorist|SUAngryMob|SUHijacker|SUSaboteur|SUScorpion|SUTechnical|SUQuadCannon|SUMarauder|SUBombTruck|SUScudLauncher)$' })) {
  $g = CellLum $newCameo.lum 512 $r.l $r.t $r.w $r.h
  $mineStrong += [pscustomobject]@{ name = $r.name; se = [Math]::Round((StrongEdge $g $r.w $r.h), 1) }
}
$retailStrong = @()
foreach ($line in [IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p[0] -notmatch '^(SAACommand|SAArtillery|SUBarracks|SUArmsDealer|SUPalace|SUBlackMarket|SUSupplyCenter|SUTunnel|SUStinger|SUWorker)$') { continue }
  $f = Join-Path $BaseDir $p[1]
  if (-not (Test-Path $f)) { continue }
  $t = ReadSheet $f 512 512
  $g = CellLum $t.lum 512 ([int]$p[4]) ([int]$p[5]) ([int]$p[8]) ([int]$p[9])
  $retailStrong += [pscustomobject]@{ name = $p[0]; se = [Math]::Round((StrongEdge $g ([int]$p[8]) ([int]$p[9])), 1) }
}
$ms = ($mineStrong | Measure-Object se -Average).Average
$rs = ($retailStrong | Measure-Object se -Average).Average
Write-Host ('strong-edge contrast (boundary band, threshold 40): retail mean = ' + [Math]::Round($rs, 1) + ' ours = ' + [Math]::Round($ms, 1))
$mineStrong | ForEach-Object { Write-Host ('   {0,-20} {1}' -f $_.name, $_.se) }
$retailStrong | ForEach-Object { Write-Host ('   retail {0,-16} {1}' -f $_.name, $_.se) }

# ---------- 3. before/after correlation ----------
Write-Host '=== before/after correlation (old drawn cells vs new renders)'
$ba = New-Object System.Collections.ArrayList
foreach ($r in $cameoRects) {
  $gn = CellLum $newCameo.lum 512 $r.l $r.t $r.w $r.h
  $go = CellLum $oldCameo.lum 512 $r.l $r.t $r.w $r.h
  $dn = DownsampleGray $gn $r.w $r.h 15
  $do = DownsampleGray $go $r.w $r.h 15
  $c = Corr $dn.g $do.g
  [void]$ba.Add([pscustomobject]@{ name = $r.name; corr = [Math]::Round($c, 3) })
}
$ba | ForEach-Object { Write-Host ('   {0,-22} {1}' -f $_.name, $_.corr) }
$changed = ($ba | Where-Object { $_.corr -lt 0.85 }).Count
Write-Host ('cells that changed materially (corr<0.85): ' + $changed + ' of ' + $ba.Count)

$baP = New-Object System.Collections.ArrayList
foreach ($r in $portRects) {
  $gn = CellLum $newPort.lum 1024 $r.l $r.t $r.w $r.h
  $go = CellLum $oldPort.lum 1024 $r.l $r.t $r.w $r.h
  $dn = DownsampleGray $gn $r.w $r.h 15
  $do = DownsampleGray $go $r.w $r.h 15
  [void]$baP.Add([pscustomobject]@{ name = $r.name; corr = [Math]::Round((Corr $dn.g $do.g), 3) })
}
$changedP = ($baP | Where-Object { $_.corr -lt 0.85 }).Count
Write-Host ('portrait cells changed materially (corr<0.85): ' + $changedP + ' of ' + $baP.Count)
