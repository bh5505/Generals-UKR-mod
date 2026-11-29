# AD-StyleProbe.ps1 - measure the SHIPPED faction art's actual style, so a brief can state
# real numbers instead of adjectives. Reports, per sample: distinct colours, luma p05/p50/p95,
# dominant-colour share, top palette entries (as hex + coverage), and the fraction of pixels
# in the blue and yellow flag families.
# Pure ASCII. Read-only.
param(
  [string]$Names = 'UkrPortrait_Strilets,UkrPortrait_Diversant,ukr_sci_counterbattery,ukr_sci_salvage,ukr_sci_recon,UkrSURebel,UkrSAScout',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$rects = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $cur = $null }
  }
}
$cache = @{}
function Get-Sheet([string]$tex) {
  if ($cache.ContainsKey($tex)) { return $cache[$tex] }
  $b = [IO.File]::ReadAllBytes((Join-Path $texDir $tex))
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $d = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $rgb = New-Object 'int[]' ($w*$h)
  for ($yy = 0; $yy -lt $h; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    for ($xx = 0; $xx -lt $w; $xx++) {
      $o = $off + (($sy*$w)+$xx)*$d
      $rgb[$yy*$w+$xx] = (([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o])
    }
  }
  $cache[$tex] = @{ W=$w; H=$h; Rgb=$rgb }
  return $cache[$tex]
}
# flag families measured on the SHIPPED textures (not from theory)
function Test-Blue([int]$r,[int]$g,[int]$b) { return ($b -gt 70 -and $b -gt ($r+30) -and $b -gt ($g+10) -and $r -lt 130) }
function Test-Yellow([int]$r,[int]$g,[int]$b) { return ($r -gt 150 -and $g -gt 110 -and $b -lt 110 -and ($r-$b) -gt 90) }

foreach ($n in ($Names -split ',')) {
  if (-not $rects.ContainsKey($n)) { '  {0}: NO CELL' -f $n; continue }
  $im = $rects[$n]
  $s = Get-Sheet $im.tex
  $counts = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $lums = New-Object 'System.Collections.Generic.List[double]'
  $nb = 0; $ny = 0; $tot = 0
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) {
      $v = $s.Rgb[$yy*$s.W+$xx]
      if ($counts.ContainsKey($v)) { $counts[$v] = $counts[$v] + 1 } else { $counts[$v] = 1 }
      $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $bl = $v -band 0xFF
      $lums.Add(0.299*$r + 0.587*$g + 0.114*$bl)
      if (Test-Blue $r $g $bl) { $nb++ }
      if (Test-Yellow $r $g $bl) { $ny++ }
      $tot++
    }
  }
  $la = $lums.ToArray(); [Array]::Sort($la)
  $p05 = $la[[int][Math]::Floor(0.05*($la.Count-1))]
  $p50 = $la[[int][Math]::Floor(0.50*($la.Count-1))]
  $p95 = $la[[int][Math]::Floor(0.95*($la.Count-1))]
  $pairs = @()
  foreach ($kv in $counts.GetEnumerator()) { $pairs += [pscustomobject]@{ RGB=$kv.Key; N=$kv.Value } }
  $dom = ($pairs | Sort-Object N -Descending | Select-Object -First 1)
  ''
  '=== {0}  ({1}x{2} on {3}) ===' -f $n, ($im.r-$im.l), ($im.b-$im.t), $im.tex
  '   distinct colours   : {0}' -f $counts.Count
  '   luma p05 / p50 / p95 : {0:N0} / {1:N0} / {2:N0}' -f $p05,$p50,$p95
  '   dominant colour     : #{0:X6}  {1:P1}' -f $dom.RGB, ($dom.N/$tot)
  '   flag blue pixels    : {0:P1}' -f ($nb/$tot)
  '   flag yellow pixels  : {0:P1}' -f ($ny/$tot)
  '   top 10 palette      :'
  foreach ($pp in ($pairs | Sort-Object N -Descending | Select-Object -First 10)) {
    $r2 = ($pp.RGB -shr 16) -band 0xFF; $g2 = ($pp.RGB -shr 8) -band 0xFF; $b2 = $pp.RGB -band 0xFF
    '      #{0:X6}  {1,5} px  {2,5:P1}' -f $pp.RGB, $pp.N, ($pp.N/$tot)
  }
}
