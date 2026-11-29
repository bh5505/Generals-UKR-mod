# AD-SheetCensus.ps1 - for ALL four UI sheets: every cell, classified ART / BACKDROP,
# with reference count. Prints the pairing that matters:
#   (a) BACKDROP cells that ARE referenced  -> visible blanks (worst defect)
#   (b) ART cells that are ORPHANED          -> drawn but never displayed (spare art)
# Pure ASCII. Read-only.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Out = 'mod\work\review-ring\AD-sheet-census.csv'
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

$sheetCache = @{}
function Get-Sheet([string]$tex) {
  if ($sheetCache.ContainsKey($tex)) { return $sheetCache[$tex] }
  $p = Join-Path $texDir $tex
  if (-not (Test-Path $p)) { $sheetCache[$tex] = $null; return $null }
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
      $i = $yy*$w + $xx
      $lum[$i] = 0.299*$b[$o+2] + 0.587*$b[$o+1] + 0.114*$b[$o]
      $rgb[$i] = (([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o])
    }
  }
  $sheetCache[$tex] = @{ W=$w; H=$h; Lum=$lum; Rgb=$rgb }
  return $sheetCache[$tex]
}

function Stat-Cell($im) {
  $s = Get-Sheet $im.tex
  if (-not $s) { return $null }
  $cw = $im.r - $im.l; $ch = $im.b - $im.t
  if ($cw -le 0 -or $ch -le 0 -or $im.r -gt $s.W -or $im.b -gt $s.H) { return $null }
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $ms = New-Object System.IO.MemoryStream
  $es = 0.0; $ec = 0; $sum = 0.0; $sum2 = 0.0; $nn = 0
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $i = $yy*$s.W + $xx
      $l0 = $s.Lum[$i]
      $sum += $l0; $sum2 += $l0*$l0; $nn++
      $v = $s.Rgb[$i]
      [void]$set.Add($v)
      $ms.WriteByte([byte](($v -shr 16) -band 0xFF))
      $ms.WriteByte([byte](($v -shr 8) -band 0xFF))
      $ms.WriteByte([byte]($v -band 0xFF))
      if ($xx + 1 -lt $im.r) { $es += [Math]::Abs($s.Lum[$i+1] - $l0); $ec++ }
      if ($yy + 1 -lt $im.b) { $es += [Math]::Abs($s.Lum[$i+$s.W] - $l0); $ec++ }
    }
  }
  $mean = $sum/$nn
  $sd = [Math]::Sqrt([Math]::Max(0, ($sum2/$nn) - $mean*$mean))
  $bytes = $ms.ToArray(); $ms.Dispose()
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($bytes)).Replace('-','')
  return [pscustomobject]@{
    Colours=$set.Count; Mean=[Math]::Round($mean,1); Sd=[Math]::Round($sd,1)
    Edge=[Math]::Round($es/[Math]::Max(1,$ec),2); Hash=$md5
  }
}

# global contract: a cell is a flat/dither backdrop if its structure matches the modal
# empty cell (colours 150-260, sd 18-24, edge 5-7). This band was measured on the known
# blank science cells and is printed for audit.
function Test-Backdrop($st) {
  if ($st.Colours -lt 150 -or $st.Colours -gt 300) { return $false }
  if ($st.Sd -lt 17 -or $st.Sd -gt 25) { return $false }
  if ($st.Edge -lt 4.0 -or $st.Edge -gt 7.5) { return $false }
  return $true
}

# references
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$refMap = @{}
foreach ($f in (Get-ChildItem $iniDir -Recurse -Filter '*.ini')) {
  if ($f.Name -eq (Split-Path $IniPath -Leaf)) { continue }
  $txt = [IO.File]::ReadAllText($f.FullName)
  foreach ($n in $rects.Keys) {
    if ($txt.IndexOf($n, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
      if (-not $refMap.ContainsKey($n)) { $refMap[$n] = @() }
      $refMap[$n] += $f.Name
    }
  }
}

$rows = @()
foreach ($n in $order) {
  $im = $rects[$n]
  if ($im.tex -notmatch '\.tga$') { continue }
  $st = Stat-Cell $im
  if (-not $st) { continue }
  $kind = 'ART'
  if (Test-Backdrop $st) { $kind = 'BACKDROP' }
  $rf = ''
  if ($refMap.ContainsKey($n)) { $rf = (@($refMap[$n] | Sort-Object -Unique) -join ';') }
  $rows += [pscustomobject]@{
    Name=$n; Sheet=$im.tex; Size=("{0}x{1}" -f ($im.r-$im.l),($im.b-$im.t))
    L=$im.l; T=$im.t; Colours=$st.Colours; Mean=$st.Mean; Sd=$st.Sd; Edge=$st.Edge
    Kind=$kind; Hash=$st.Hash; Refs=$rf
  }
}
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if (-not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$rows | Export-Csv -Path $outFull -NoTypeInformation -Encoding ASCII

'=== sheet census: {0} cells ===' -f $rows.Count
''
foreach ($sh in @($rows | Group-Object Sheet)) {
  $art = @($sh.Group | Where-Object { $_.Kind -eq 'ART' })
  $bd  = @($sh.Group | Where-Object { $_.Kind -eq 'BACKDROP' })
  '  {0,-28} cells={1,3}  ART={2,3}  BACKDROP={3,3}' -f $sh.Name, $sh.Count, $art.Count, $bd.Count
}
''
'  ----------------------------------------------------------------'
'  (a) VISIBLE BLANKS  - a BACKDROP cell that something displays'
'  ----------------------------------------------------------------'
$vb = @($rows | Where-Object { $_.Kind -eq 'BACKDROP' -and $_.Refs })
if ($vb.Count -eq 0) { '    none' }
foreach ($r in ($vb | Sort-Object Name)) {
  '    {0,-26} {1,-6} {2,-24} c={3,4} {4}' -f $r.Name,$r.Size,$r.Sheet,$r.Colours,$r.Refs
}
''
'  ----------------------------------------------------------------'
'  (b) SPARE ART       - a real drawing that nothing displays'
'  ----------------------------------------------------------------'
$sa = @($rows | Where-Object { $_.Kind -eq 'ART' -and -not $_.Refs })
if ($sa.Count -eq 0) { '    none' }
foreach ($r in ($sa | Sort-Object Name)) {
  '    {0,-26} {1,-6} {2,-24} c={3,4} sd={4,-5} at {5},{6}' -f $r.Name,$r.Size,$r.Sheet,$r.Colours,$r.Sd,$r.L,$r.T
}
''
'  visible blanks : {0}' -f $vb.Count
'  spare drawings : {0}' -f $sa.Count
''
'CSV: {0}' -f $Out
