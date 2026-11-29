# AD-SciCensus.ps1 - census of every cell on ukr_ui_sci60.tga:
# rect, distinct colours, luma sd, edge density, MD5, whether the art is REAL or the cell is
# the sheet's flat backdrop, and whether any INI references it.
# Purpose: decide whether the 9 blank ButtonImage cells can be repointed to already-drawn
# icons on the same sheet (a zero-illustration fix) instead of commissioning 9 drawings.
# Pure ASCII. Read-only.
param(
  [string]$Tex = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Out = 'mod\work\review-ring\AD-sci-census.csv'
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

$texPath = if ([IO.Path]::IsPathRooted($Tex)) { $Tex } else { Join-Path $texDir $Tex }
$b = [IO.File]::ReadAllBytes($texPath)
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

# reference: a cell known to be pure backdrop = bottom-right 60x48 of the sheet
function Stat-Rect([int]$l, [int]$t, [int]$r, [int]$bt) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $buf = New-Object System.IO.MemoryStream
  $es = 0.0; $ec = 0; $s = 0.0; $s2 = 0.0; $nn = 0
  for ($yy = $t; $yy -lt $bt; $yy++) {
    for ($xx = $l; $xx -lt $r; $xx++) {
      $i = $yy*$w + $xx
      $l0 = $lum[$i]
      $s += $l0; $s2 += $l0*$l0; $nn++
      [void]$set.Add($rgb[$i])
      $v = $rgb[$i]
      $buf.WriteByte([byte](($v -shr 16) -band 0xFF))
      $buf.WriteByte([byte](($v -shr 8) -band 0xFF))
      $buf.WriteByte([byte]($v -band 0xFF))
      if ($xx + 1 -lt $r) { $es += [Math]::Abs($lum[$i+1] - $l0); $ec++ }
      if ($yy + 1 -lt $bt) { $es += [Math]::Abs($lum[$i+$w] - $l0); $ec++ }
    }
  }
  $mean = $s/$nn
  $sd = [Math]::Sqrt([Math]::Max(0, ($s2/$nn) - $mean*$mean))
  $bytes = $buf.ToArray(); $buf.Dispose()
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($bytes)).Replace('-','')
  return [pscustomobject]@{
    Colours=$set.Count; Mean=[Math]::Round($mean,1); Sd=[Math]::Round($sd,1)
    Edge=[Math]::Round(($es/[Math]::Max(1,$ec)),2); Hash=$md5
  }
}

# backdrop reference signature
$bgr = Stat-Rect ($w-62) ($h-50) ($w-2) ($h-2)

# references
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$refs = @{}
foreach ($f in (Get-ChildItem $iniDir -Recurse -Filter '*.ini')) {
  if ($f.Name -eq (Split-Path $IniPath -Leaf)) { continue }
  $txt = [IO.File]::ReadAllText($f.FullName)
  foreach ($n in $rects.Keys) {
    if ($txt.IndexOf($n, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
      if (-not $refs.ContainsKey($n)) { $refs[$n] = @() }
      $refs[$n] += $f.Name
    }
  }
}

$rows = @()
foreach ($n in $order) {
  $im = $rects[$n]
  if ($im.tex -ne $Tex) { continue }
  $st = Stat-Rect $im.l $im.t $im.r $im.b
  # A cell is BACKDROP when it matches the backdrop's structure: same colour count ballpark
  # and the same hash family. Exact hash equality is the strongest signal; dither is
  # deterministic so an unmoved backdrop block hashes identically.
  $kind = 'ART'
  if ($st.Hash -eq $bgr.Hash) { $kind = 'BACKDROP(exact)' }
  elseif ($st.Colours -lt 220 -and $st.Sd -lt 23 -and $st.Sd -gt 15) { $kind = 'BACKDROP(likely)' }
  $rf = ''
  if ($refs.ContainsKey($n)) { $rf = (@($refs[$n] | Sort-Object -Unique) -join ';') }
  $rows += [pscustomobject]@{
    Name=$n; L=$im.l; T=$im.t; R=$im.r; B=$im.b
    Colours=$st.Colours; Mean=$st.Mean; Sd=$st.Sd; Edge=$st.Edge
    Kind=$kind; Hash=$st.Hash; Refs=$rf
  }
}
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if (-not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$rows | Export-Csv -Path $outFull -NoTypeInformation -Encoding ASCII

'=== {0} cell census ===' -f $Tex
'  backdrop reference: colours={0} sd={1} edge={2} hash={3}' -f $bgr.Colours,$bgr.Sd,$bgr.Edge,$bgr.Hash.Substring(0,12)
''
'  {0,-24} {1,-14} {2,5} {3,6} {4,5} {5,6}  {6,-16} {7}' -f 'name','rect','cfg','sd','edge','mean','kind','refs'
foreach ($r in $rows) {
  '  {0,-24} {1,-14} {2,5} {3,6} {4,5} {5,6}  {6,-16} {7}' -f `
    $r.Name, ("{0},{1}-{2},{3}" -f $r.L,$r.T,$r.R,$r.B), $r.Colours, $r.Sd, $r.Edge, $r.Mean, $r.Kind, $r.Refs
}
''
$art = @($rows | Where-Object { $_.Kind -eq 'ART' })
$bd  = @($rows | Where-Object { $_.Kind -ne 'ART' })
'  ART cells      : {0}' -f $art.Count
'  BACKDROP cells : {0}' -f $bd.Count
''
'  --- BACKDROP cells that are REFERENCED (visible on a button) ---'
foreach ($r in ($bd | Where-Object { $_.Refs } | Sort-Object Name)) {
  '    {0,-24} rect {1},{2}  refs: {3}' -f $r.Name,$r.L,$r.T,$r.Refs
}
''
'  --- ART cells that are ORPHANED (drawn but never displayed) ---'
foreach ($r in ($art | Where-Object { -not $_.Refs } | Sort-Object Name)) {
  '    {0,-24} rect {1},{2}  colours={3}' -f $r.Name,$r.L,$r.T,$r.Colours
}
''
'CSV: {0}' -f $Out
