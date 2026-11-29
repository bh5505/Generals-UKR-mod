# AD-GroupJudge.ps1 - per-DUPLICATE-GROUP verdict: is the group "one drawing reused", or
# "the same emptiness reused"?
#
# Discriminator (no image viewing, no heuristics about subject matter):
#   For each sheet, the art cells and the blank cells separate cleanly on DISTINCT COLOUR
#   COUNT and on LUMA STRUCTURE. A drawn subject carries form: hundreds to thousands of
#   colours, and its luma histogram is broadly spread. A cell pointing at the sheet's flat
#   backdrop carries only the backdrop's dither: a narrow colour set and a spike in the
#   histogram (the whole cell is one or two luma bands).
#
#   Reported per cell:  colours, luma p05/p50/p95, band share (fraction of pixels inside the
#   single most-populated 16-luma band), and the sheet's median colours for comparison.
#
# Verdict per group:
#   BLANK-GROUP  : every member is a backdrop cell (colours well below the sheet median,
#                  band share > 0.55). Nothing was drawn. Needs 1 real image per cell.
#   ONE-DRAWING  : members share real form (colours near/above sheet median).
# Pure ASCII. Read-only.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Out     = 'mod\work\review-ring\AD-group-judge.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$rects = @{}; $order = @()
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0; t=0; r=0; b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $order += $cur.n; $cur = $null }
  }
}

$plane = @{}
function Get-Plane([string]$tex) {
  if ($plane.ContainsKey($tex)) { return $plane[$tex] }
  $p = Join-Path $texDir $tex
  if (-not (Test-Path $p)) { $plane[$tex] = $null; return $null }
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $dd = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $lum = New-Object 'double[]' ($w*$h)
  $rgb = New-Object 'int[]' ($w*$h)
  for ($yy = 0; $yy -lt $h; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    $base = $off + ($sy*$w)*$dd
    for ($xx = 0; $xx -lt $w; $xx++) {
      $o = $base + $xx*$dd
      $r = $b[$o+2]; $g = $b[$o+1]; $bl = $b[$o]
      $i = $yy*$w + $xx
      $lum[$i] = 0.299*$r + 0.587*$g + 0.114*$bl
      $rgb[$i] = (([int]$r -shl 16) -bor ([int]$g -shl 8) -bor [int]$bl)
    }
  }
  $plane[$tex] = @{ W=$w; H=$h; Lum=$lum; Rgb=$rgb }
  return $plane[$tex]
}

function Measure-Cell($im) {
  $pl = Get-Plane $im.tex
  if (-not $pl) { return $null }
  $cw = $im.r - $im.l; $ch = $im.b - $im.t
  if ($cw -le 0 -or $ch -le 0) { return $null }
  if ($im.r -gt $pl.W -or $im.b -gt $pl.H) { return $null }
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $hist = New-Object 'int[]' 16
  $lums = New-Object 'double[]' ($cw*$ch)
  $k = 0
  $es = 0.0; $ec = 0
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $i = $yy*$pl.W + $xx
      $l = $pl.Lum[$i]
      $lums[$k] = $l; $k++
      [void]$set.Add($pl.Rgb[$i])
      $hb = [int][Math]::Floor($l/16)
      if ($hb -lt 0) { $hb = 0 }
      if ($hb -gt 15) { $hb = 15 }
      $hist[$hb]++
      if ($xx + 1 -lt $im.r) { $es += [Math]::Abs($pl.Lum[$i+1] - $l); $ec++ }
      if ($yy + 1 -lt $im.b) { $es += [Math]::Abs($pl.Lum[$i+$pl.W] - $l); $ec++ }
    }
  }
  $sorted = $lums.Clone()
  [Array]::Sort($sorted)
  $p05 = $sorted[[int][Math]::Floor(0.05*($k-1))]
  $p50 = $sorted[[int][Math]::Floor(0.50*($k-1))]
  $p95 = $sorted[[int][Math]::Floor(0.95*($k-1))]
  $maxb = 0
  for ($i = 0; $i -lt 16; $i++) { if ($hist[$i] -gt $maxb) { $maxb = $hist[$i] } }
  return [pscustomobject]@{
    W=$cw; H=$ch; Colours=$set.Count
    P05=[Math]::Round($p05,1); P50=[Math]::Round($p50,1); P95=[Math]::Round($p95,1)
    BandShare=[Math]::Round($maxb/$k,3)
    Edge=[Math]::Round(($es/[Math]::Max(1,$ec)),2)
  }
}

# measure every cell once
$meas = @{}
foreach ($n in $order) { $m = Measure-Cell $rects[$n]; if ($m) { $meas[$n] = $m } }

# sheet medians
$sheetMedian = @{}
foreach ($tex in @($rects.Values | ForEach-Object { $_.tex } | Sort-Object -Unique)) {
  $cs = @()
  foreach ($n in $order) { if ($rects[$n].tex -eq $tex -and $meas.ContainsKey($n)) { $cs += $meas[$n].Colours } }
  if ($cs.Count -gt 0) {
    $s = $cs | Sort-Object
    $sheetMedian[$tex] = $s[[int][Math]::Floor($s.Count/2)]
  }
}

# roles from INI references
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$roleIndex = @{}
foreach ($f in (Get-ChildItem $iniDir -Recurse -Filter '*.ini')) {
  if ($f.Name -eq (Split-Path $IniPath -Leaf)) { continue }
  foreach ($line in [IO.File]::ReadLines($f.FullName)) {
    $m = [regex]::Match($line, '(ButtonImage|SelectPortrait|GeneralImage|UnitImage|ScienceImage)\s*=\s*([A-Za-z0-9_]+)')
    if (-not $m.Success) { continue }
    $nm = $m.Groups[2].Value
    if (-not $roleIndex.ContainsKey($nm)) { $roleIndex[$nm] = @{} }
    $roleIndex[$nm][$m.Groups[1].Value] = 1
  }
}

# group by (size, colours, p50 rounded) + exact hash proxy: use full pixel tuple of stats.
# The gate uses exact MD5 of raw pixels; here we regroup on the same exact key by re-hashing.
function Get-RawKey($im) {
  $pl = Get-Plane $im.tex
  if (-not $pl) { return $null }
  $cw = $im.r - $im.l; $ch = $im.b - $im.t
  if ($cw -le 0 -or $ch -le 0) { return $null }
  if ($im.r -gt $pl.W -or $im.b -gt $pl.H) { return $null }
  $buf = New-Object System.IO.MemoryStream
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $v = $pl.Rgb[$yy*$pl.W+$xx]
      $buf.WriteByte([byte](($v -shr 16) -band 0xFF))
      $buf.WriteByte([byte](($v -shr 8) -band 0xFF))
      $buf.WriteByte([byte]($v -band 0xFF))
    }
  }
  $bytes = $buf.ToArray()
  $buf.Dispose()
  return [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($bytes)).Replace('-','')
}

$hash = @{}
foreach ($n in $order) { $h = Get-RawKey $rects[$n]; if ($h) { $hash[$n] = $h } }

$groups = @{}
foreach ($n in $hash.Keys) {
  $h = $hash[$n]
  if (-not $groups.ContainsKey($h)) { $groups[$h] = @() }
  $groups[$h] += $n
}

$outRows = @()
$gi = 0
foreach ($h in ($groups.Keys | Sort-Object { -$groups[$_].Count })) {
  $members = @($groups[$h] | Sort-Object)
  if ($members.Count -lt 2) { continue }
  $gi++
  $blankCount = 0
  foreach ($n in $members) {
    if (-not $meas.ContainsKey($n)) { continue }
    $m = $meas[$n]
    $med = $sheetMedian[$rects[$n].tex]
    $isBlank = ($m.Colours -lt ($med * 0.5)) -and ($m.BandShare -gt 0.5)
    if ($isBlank) { $blankCount++ }
    $roles = ''
    if ($roleIndex.ContainsKey($n)) { $roles = (@($roleIndex[$n].Keys | Sort-Object) -join '|') }
    $outRows += [pscustomobject]@{
      Group=$gi; Members=$members.Count; Name=$n; Sheet=$rects[$n].tex
      Size=("{0}x{1}" -f $m.W,$m.H)
      Colours=$m.Colours; SheetMedian=$med
      P05=$m.P05; P50=$m.P50; P95=$m.P95
      BandShare=$m.BandShare; Edge=$m.Edge
      Blank=if ($isBlank) { 'YES' } else { 'no' }
      Roles=if ($roles) { $roles } else { 'ORPHAN' }
    }
  }
  $verdict = 'ONE-DRAWING'
  if ($blankCount -eq $members.Count) { $verdict = 'BLANK-GROUP' }
  elseif ($blankCount -gt 0) { $verdict = 'MIXED' }
  foreach ($r in $outRows) { if ($r.Group -eq $gi) { $r | Add-Member -NotePropertyName GroupVerdict -NotePropertyValue $verdict -Force } }
}

$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if (-not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$outRows | Export-Csv -Path $outFull -NoTypeInformation -Encoding ASCII

'=== AD group judge - {0} duplicate groups ===' -f $gi
''
foreach ($g in (1..$gi)) {
  $rs = @($outRows | Where-Object { $_.Group -eq $g })
  if ($rs.Count -eq 0) { continue }
  'GROUP {0}  [{1}]  {2} cells' -f $g, $rs[0].GroupVerdict, $rs.Count
  foreach ($r in $rs) {
    '   {0,-30} {1,-7} c={2,5} (sheet med {3,5}) p05/50/95={4}/{5}/{6} band={7,-5} edge={8,-5} blank={9,-3} {10}' -f `
      $r.Name,$r.Size,$r.Colours,$r.SheetMedian,$r.P05,$r.P50,$r.P95,$r.BandShare,$r.Edge,$r.Blank,$r.Roles
  }
  ''
}
'CSV: {0}' -f $Out
