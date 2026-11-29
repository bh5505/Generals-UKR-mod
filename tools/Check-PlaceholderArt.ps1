# Check-PlaceholderArt.ps1
# GATE: a MappedImage cell must not be filled with a flat placeholder colour.
#
# WHY THIS EXISTS (2026-11-28): Grok returned 4-colour yellow (#FFD500) placeholder tiles for 48
# images. They were packed into the shipped sheets anyway. The result in game: build icons that
# are solid yellow boxes, and 23 pairs of cameo cells that are byte-identical to each other
# (because the placeholders were all the same fill). The user's complaint "the icons look pale,
# samey, garbage shapes" was this.
#
# The rule: a displayable cell must not be dominated by a single flat colour, and must not be one
# of the known placeholder fills.
#
# SELF-TEST: run with -SelfTest to inject a synthetic placeholder sheet and prove the rule fires,
# plus a synthetic healthy sheet and prove it does not (a check that never fails is not a check).
param(
  [switch]$SelfTest,
  [switch]$SkipFreshPack
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

# known placeholder fills (the ones Grok actually returned)
$placeholderFills = @(
  @(255,213,0),    # #FFD500  the Ukrainian yellow - used as a flat fill
  @(0,87,183),     # #0057B7  the Ukrainian blue
  @(74,82,64)      # #4A5240  the olive fill seen on UkrSUPalace
)

function Get-CellStats([byte[]]$b, [int]$w, [int]$h, [int]$div, [bool]$top, [int]$off, $im) {
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($cw -le 0 -or $ch -le 0) { return $null }
  $counts = @{}
  $total = 0
  for ($y=0; $y -lt $ch; $y++) {
    $sy = if ($top) { $im.T+$y } else { $h-1-($im.T+$y) }
    for ($x=0; $x -lt $cw; $x++) {
      $o = $off + (($sy*$w) + ($im.L+$x))*$div
      if ($o+2 -ge $b.Length) { continue }
      $k = ($b[$o+2] -shl 16) -bor ($b[$o+1] -shl 8) -bor $b[$o]
      if ($counts.ContainsKey($k)) { $counts[$k]++ } else { $counts[$k] = 1 }
      $total++
    }
  }
  if ($total -eq 0) { return $null }
  $topKey = ($counts.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 1)
  return [pscustomobject]@{
    Distinct = $counts.Count
    DominantColour = $topKey.Key
    DominantPct = [math]::Round(100.0 * $topKey.Value / $total, 1)
    Total = $total
  }
}

function Test-IsPlaceholder($st) {
  if (-not $st) { return $false }
  # a real illustrated icon never has <=6 distinct colours over a whole cell
  if ($st.Distinct -le 6) { return $true }
  # nor is it ~one flat fill
  if ($st.DominantPct -ge 88) { return $true }
  foreach ($f in $placeholderFills) {
    $k = ($f[0] -shl 16) -bor ($f[1] -shl 8) -bor $f[2]
    if ($st.DominantColour -eq $k -and $st.DominantPct -ge 55) { return $true }
  }
  return $false
}

# ---------------------------------------------------------------------------- SELF TEST
if ($SelfTest) {
  Add-Type -AssemblyName System.Drawing
  '=== SELF TEST ==='

  # build a synthetic 2-cell sheet: cell A = flat yellow placeholder, cell B = graded art
  $w = 120; $h = 48
  $bytes = New-Object System.Collections.Generic.List[byte]
  foreach ($v in @(0,0,2,0,0,0,0,0,0,0,0,0,($w -band 0xFF),(($w -shr 8) -band 0xFF),($h -band 0xFF),(($h -shr 8) -band 0xFF),24,0x20)) { $bytes.Add($v) }
  for ($y=0; $y -lt $h; $y++) {
    for ($x=0; $x -lt $w; $x++) {
      if ($x -lt 60) { $bytes.Add(0); $bytes.Add(213); $bytes.Add(255) }             # flat yellow (BGR)
      else { $g = [int](20 + ($y * 4)); $bytes.Add([byte]$g); $bytes.Add([byte]($g+20)); $bytes.Add([byte]($g+40)) }  # graded
    }
  }
  $b = $bytes.ToArray()

  $phCell = [pscustomobject]@{ L=1; T=1; R=61; B=49 }
  $okCell = [pscustomobject]@{ L=61; T=1; R=121; B=49 }

  $stPh = Get-CellStats $b $w $h 3 $true 18 $phCell
  $stOk = Get-CellStats $b $w $h 3 $true 18 $okCell

  $phFired = Test-IsPlaceholder $stPh
  $okFired = Test-IsPlaceholder $stOk

  '   placeholder cell : distinct={0} dominant={1}%  -> flagged={2}' -f $stPh.Distinct, $stPh.DominantPct, $phFired
  '   healthy cell     : distinct={0} dominant={1}%  -> flagged={2}' -f $stOk.Distinct, $stOk.DominantPct, $okFired

  $ok = ($phFired -eq $true -and $okFired -eq $false)
  if ($ok) { 'RESULT: PASS - self-test fired on the injected placeholder and stayed silent on healthy art' }
  else { 'RESULT: FAIL - self-test did not behave (rule is wrong)' }
  exit $(if ($ok) { 0 } else { 1 })
}

# ---------------------------------------------------------------------------- the real check
if (-not (Test-Path $hc)) { 'RESULT: FAIL - mapped image INI not found'; exit 1 }
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$cache = @{}
$bad = @(); $checked = 0
foreach ($im in $imgs) {
  if ($im.Tex -notmatch '\.tga$') { continue }
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($cw -le 0 -or $ch -le 0 -or $cw -gt 300 -or $ch -gt 300) { continue }
  if (-not $cache.ContainsKey($im.Tex)) {
    $p = Join-Path $texDir $im.Tex
    if (-not (Test-Path $p)) { continue }
    $bb = [System.IO.File]::ReadAllBytes($p)
    $ww = [int]$bb[12]+([int]$bb[13] -shl 8); $hh = [int]$bb[14]+([int]$bb[15] -shl 8)
    $dd = [int]($bb[16]/8); $tp = [bool]($bb[17] -band 0x20); $of = 18
    if ($bb[1] -ne 0) { $of += $bb[0]*4 }
    $cache[$im.Tex] = @{ B=$bb; W=$ww; H=$hh; D=$dd; T=$tp; O=$of }
  }
  $s = $cache[$im.Tex]
  if ($im.R -gt $s.W -or $im.B -gt $s.H) { continue }
  $st = Get-CellStats $s.B $s.W $s.H $s.D $s.T $s.O $im
  if (-not $st) { continue }
  $checked++
  if (Test-IsPlaceholder $st) {
    $bad += [pscustomobject]@{ Name=$im.Name; Tex=$im.Tex; Distinct=$st.Distinct; DominantPct=$st.DominantPct }
  }
}

'=== Check-PlaceholderArt ==='
'   cells checked: ' + $checked
'   placeholder cells: ' + $bad.Count
if ($bad.Count -gt 0) {
  '   (<=6 distinct colours, or ~one flat fill)'
  $bad | Sort-Object Name | ForEach-Object { '      {0,-28} {1,3} colours  {2,5}% dominant  [{3}]' -f $_.Name, $_.Distinct, $_.DominantPct, $_.Tex }
  ''
  'RESULT: FAIL - {0} cell(s) are flat placeholders, not illustrations' -f $bad.Count
  exit 1
}
'RESULT: PASS - no cell is a flat placeholder'
exit 0
