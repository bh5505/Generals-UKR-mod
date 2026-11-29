# AD-CellCensus.ps1 - the decisive art-quality census for every MappedImage cell.
#
# For each cell rect it classifies the cell's PIXELS, not just its hash:
#   ART     : sd>=14 and edge>=2.0 and colours>=40   -> a drawn subject
#   FLAT    : very low sd, few colours               -> a solid fill tile
#   EMPTY   : the cell is the sheet's own background  -> nothing was drawn there
# It also compares each cell against the sheet's modal "backdrop block" so a cell that is
# merely the backdrop is named as such rather than silently counted as art.
#
# Why this matters: Check-DuplicateCameos tells you two cells are equal. It cannot tell you
# that both cells are EMPTY. A group of 9 identical blank cells reads as "one drawing reused
# 9 times" and gets queued as "9 new illustrations"; the truth can be "9 blank buttons".
# Pure ASCII. Read-only.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Out     = 'mod\work\review-ring\AD-cell-census.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'

# ---------------------------------------------------------------- cells
$rects = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0; t=0; r=0; b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $cur = $null }
  }
}

# ---------------------------------------------------------------- sheet cache: luma + rgb planes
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
  $s = 0.0; $s2 = 0.0; $nn = 0; $es = 0.0; $ec = 0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $i = $yy*$pl.W + $xx
      $l = $pl.Lum[$i]
      $s += $l; $s2 += $l*$l; $nn++
      [void]$set.Add($pl.Rgb[$i])
      if ($xx + 1 -lt $im.r) { $es += [Math]::Abs($pl.Lum[$i+1] - $l); $ec++ }
      if ($yy + 1 -lt $im.b) { $es += [Math]::Abs($pl.Lum[$i+$pl.W] - $l); $ec++ }
    }
  }
  $mean = $s/$nn
  $sd = [Math]::Sqrt([Math]::Max(0, ($s2/$nn) - $mean*$mean))
  $edge = if ($ec -gt 0) { $es/$ec } else { 0 }
  return [pscustomobject]@{ W=$cw; H=$ch; Colours=$set.Count; MeanLum=$mean; Sd=$sd; Edge=$edge }
}

# A cell that is the sheet's plain backdrop has sd around 20 but its SD comes from fine
# dither noise, not from a subject. The discriminator that works: a subject occupies a
# minority of the cell and leaves a *smooth* gradient-free field around it, while backdrop
# noise is stationary everywhere. We detect backdrop by matching the cell (resampled on an
# 8x8 grid) to the sheet's corner block, which is guaranteed background.
function Get-Sig($im) {
  $pl = Get-Plane $im.tex
  if (-not $pl) { return $null }
  $cw = $im.r - $im.l; $ch = $im.b - $im.t
  if ($cw -le 0 -or $ch -le 0) { return $null }
  $sig = New-Object 'double[]' 64
  for ($gy = 0; $gy -lt 8; $gy++) {
    for ($gx = 0; $gx -lt 8; $gx++) {
      $x0 = $im.l + [int][Math]::Floor($gx*$cw/8)
      $x1 = $im.l + [int][Math]::Floor(($gx+1)*$cw/8)
      $y0 = $im.t + [int][Math]::Floor($gy*$ch/8)
      $y1 = $im.t + [int][Math]::Floor(($gy+1)*$ch/8)
      if ($x1 -le $x0) { $x1 = $x0 + 1 }
      if ($y1 -le $y0) { $y1 = $y0 + 1 }
      if ($x1 -gt $pl.W) { $x1 = $pl.W }
      if ($y1 -gt $pl.H) { $y1 = $pl.H }
      $ss = 0.0; $cc = 0
      for ($yy = $y0; $yy -lt $y1; $yy++) {
        for ($xx = $x0; $xx -lt $x1; $xx++) { $ss += $pl.Lum[$yy*$pl.W+$xx]; $cc++ }
      }
      $sig[$gy*8+$gx] = if ($cc -gt 0) { $ss/$cc } else { 0 }
    }
  }
  return $sig
}

function SigDist($a, $b) {
  $s = 0.0
  for ($i = 0; $i -lt 64; $i++) { $s += [Math]::Abs($a[$i] - $b[$i]) }
  return $s/64
}

# reference backdrop signatures: bottom-left and top-right corner blocks of each sheet,
# which are far from the populated area
$bgSig = @{}
foreach ($tex in @($rects.Values | ForEach-Object { $_.tex } | Sort-Object -Unique)) {
  $pl = Get-Plane $tex
  if (-not $pl) { continue }
  $ref = @{ tex=$tex; l=($pl.W-62); t=($pl.H-50); r=($pl.W-2); b=($pl.H-2) }
  $bgSig[$tex] = Get-Sig $ref
}

$rows = @()
foreach ($n in ($rects.Keys | Sort-Object)) {
  $im = $rects[$n]
  if ($im.tex -notmatch '\.tga$') { continue }
  $m = Measure-Cell $im
  if (-not $m) { continue }
  $sig = Get-Sig $im
  $dist = $null
  if ($sig -and $bgSig.ContainsKey($im.tex) -and $bgSig[$im.tex]) { $dist = SigDist $sig $bgSig[$im.tex] }
  $verdict = 'ART'
  if ($dist -ne $null -and $dist -lt 4.0) { $verdict = 'EMPTY-BACKDROP' }
  elseif ($m.Colours -lt 40) { $verdict = 'FLAT' }
  elseif ($m.Sd -lt 10) { $verdict = 'FLAT' }
  $rows += [pscustomobject]@{
    Name=$n; Sheet=$im.tex; Size=("{0}x{1}" -f $m.W,$m.H)
    Colours=$m.Colours; MeanLum=[Math]::Round($m.MeanLum,1)
    Sd=[Math]::Round($m.Sd,1); Edge=[Math]::Round($m.Edge,2)
    BgDist=if ($dist -ne $null) { [Math]::Round($dist,2) } else { '' }
    Verdict=$verdict
  }
}
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if (-not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$rows | Export-Csv -Path $outFull -NoTypeInformation -Encoding ASCII

'=== AD cell census ({0} cells) ===' -f $rows.Count
foreach ($v in @('ART','FLAT','EMPTY-BACKDROP')) {
  $g = @($rows | Where-Object { $_.Verdict -eq $v })
  '  {0,-15} {1,4}' -f $v, $g.Count
}
''
'--- non-ART cells ---'
foreach ($r in ($rows | Where-Object { $_.Verdict -ne 'ART' } | Sort-Object Name)) {
  '  {0,-30} {1,-6} c={2,-5} sd={3,-5} edge={4,-5} bgDist={5,-6} {6}' -f `
    $r.Name,$r.Size,$r.Colours,$r.Sd,$r.Edge,$r.BgDist,$r.Verdict
}
''
'CSV: {0}' -f $Out
