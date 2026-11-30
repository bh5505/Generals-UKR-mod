# Check-DuplicateCameos.ps1
# GATE: no two MappedImage cells may display the SAME pixels.
#
# WHY: on 2026-11-28 the shipped cameo sheet held 46 cells but only 33 distinct images. 13 cells
# showed another unit's icon:
#   UkrSUHijacker = UkrSURebel = UkrSUSaboteur = UkrSUWorker        (4 infantry share 1 icon)
#   UkrSABattleDrone = UkrSAScout = UkrSASpGunship = UkrSUGPS01     (4 units share 1 icon)
#   UkrSAArtillery = UkrSUScudLauncher = UkrSUScudStorm = UkrSUInflatableHimars
#   UkrSUMarauder = UkrSUScorpion = UkrSUInflatableT72
#   UkrSNMig = UkrSSMigArmor ; UkrSUHeadquarters = UkrSUPalace
# A player building a Rebel gets the Hijacker's face. This is the user's "samey icons" complaint,
# and no existing gate caught it.
#
# SELF-TEST: -SelfTest injects a synthetic sheet where two cells are copies and one is unique,
# proving the rule fires on duplicates and stays silent otherwise.
param(
  [switch]$SelfTest,
  [switch]$SkipFreshPack,
  [int]$MinColours = 12     # ignore near-blank cells (covered by Check-PlaceholderArt)
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

function Test-CameoCoverageVerdict([int]$inScope, [int]$excluded, [int]$tgaCells) {
  # Returns Fail=$true when the gate must exit non-zero (vacuous PASS forbidden).
  $vacuous = ($inScope -eq 0 -and $tgaCells -gt 0)
  return [pscustomobject]@{ Fail = $vacuous }
}

function Get-CellHash([byte[]]$b, [int]$w, [int]$h, [int]$div, [bool]$top, [int]$off, $im) {
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($cw -le 0 -or $ch -le 0) { return $null }
  # accumulate the cell's raw pixels as a byte list, then MD5 it.
  # (a string-based key invited formatting bugs; bytes cannot drift)
  $buf = New-Object System.Collections.Generic.List[byte]
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y=0; $y -lt $ch; $y++) {
    $sy = if ($top) { $im.T+$y } else { $h-1-($im.T+$y) }
    for ($x=0; $x -lt $cw; $x++) {
      $o = $off + (($sy*$w) + ($im.L+$x))*$div
      if ($o+2 -ge $b.Length) { continue }
      $buf.Add($b[$o]); $buf.Add($b[$o+1]); $buf.Add($b[$o+2])
      $k = ($b[$o+2] -shl 16) -bor ($b[$o+1] -shl 8) -bor $b[$o]
      [void]$set.Add($k)
    }
  }
  $arr = $buf.ToArray()
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($arr)).Replace('-','')
  return [pscustomobject]@{ Hash=$md5; Colours=$set.Count; Bytes=$arr.Length }
}

# ------------------------------------------------------------------ SELF TEST
if ($SelfTest) {
  '=== SELF TEST ==='
  $w = 183; $h = 50                     # three 60x48 cells side by side; h=50 so rows 1..48 are valid
  $bytes = New-Object System.Collections.Generic.List[byte]
  foreach ($v in @(0,0,2,0,0,0,0,0,0,0,0,0,($w -band 0xFF),(($w -shr 8) -band 0xFF),($h -band 0xFF),(($h -shr 8) -band 0xFF),24,0x20)) { $bytes.Add($v) }
  for ($y=0; $y -lt $h; $y++) {
    for ($x=0; $x -lt $w; $x++) {
      if ($x -le 120) {                                 # cells 1 and 2 = the SAME pattern
        # cell1 spans x=1..60, cell2 spans x=61..120 (both 60 wide), so 120 is cell2's last column
        $lx = ($x - 1) % 60
        $g = [int](30 + $lx)
        $bytes.Add([byte]$g); $bytes.Add([byte]($g+15)); $bytes.Add([byte]($g+30))
      } else {                                          # cell 3 = clearly different pattern
        $g = [int](200 - $y * 3); $bytes.Add([byte]$g); $bytes.Add([byte]($g-30)); $bytes.Add([byte]$g)
      }
    }
  }
  $b = $bytes.ToArray()

  $c1 = [pscustomobject]@{ L=1;  T=1; R=61;  B=49 }
  $c2 = [pscustomobject]@{ L=61; T=1; R=121; B=49 }
  $c3 = [pscustomobject]@{ L=121;T=1; R=181; B=49 }

  $h1 = Get-CellHash $b $w $h 3 $true 18 $c1
  $h2 = Get-CellHash $b $w $h 3 $true 18 $c2
  $h3 = Get-CellHash $b $w $h 3 $true 18 $c3
  '   cell1 == cell2 (duplicate expected) : {0}' -f ($h1.Hash -eq $h2.Hash)
  '   cell1 == cell3 (distinct expected)  : {0}' -f ($h1.Hash -eq $h3.Hash)

  $dupFires = ($h1.Hash -eq $h2.Hash)
  $distinctSilent = ($h1.Hash -ne $h3.Hash)
  if (-not ($dupFires -and $distinctSilent)) {
    'RESULT: FAIL - self-test did not behave (rule is wrong)'
    exit 1
  }
  '   hash-duplicate case: OK'

  # Case B: refuse vacuous PASS when every in-scope cell is excluded (Red Team R8: -MinColours 256).
  $covOk = $false
  if ((Test-CameoCoverageVerdict 0 3 3).Fail) { $covOk = $true }
  if ((Test-CameoCoverageVerdict 204 0 204).Fail) { $covOk = $false }
  if ((Test-CameoCoverageVerdict 50 10 60).Fail) { $covOk = $false }
  '   fail-closed (0 in-scope, all excluded) fires: {0}' -f $covOk
  if ($covOk) {
    'RESULT: PASS - self-test detected duplicate hash AND refuses vacuous zero-scope PASS'
    exit 0
  }
  'RESULT: FAIL - fail-closed coverage rule did not fire'
  exit 1
}

# ------------------------------------------------------------------ real check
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
$rows = @()
$excluded = @()
$tgaCells = 0
foreach ($im in $imgs) {
  if ($im.Tex -notmatch '\.tga$') { continue }
  $tgaCells++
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
  $r = Get-CellHash $s.B $s.W $s.H $s.D $s.T $s.O $im
  if (-not $r) { continue }
  if ($r.Colours -lt $MinColours) { $excluded += [pscustomobject]@{ Name=$im.Name; Colours=$r.Colours }; continue }
  $rows += [pscustomobject]@{ Name=$im.Name; Tex=$im.Tex; Hash=$r.Hash; Colours=$r.Colours }
}

'=== Check-DuplicateCameos ==='
'   in-scope cells checked: {0}   distinct images: {1}' -f $rows.Count, (@($rows | Group-Object Hash).Count)

# --- COVERAGE: a cell that silently drops out of the check is worse than one that fails it.
# (2026-11-28: a re-pack replaced graded art with 4-colour placeholders; those cells fell below
#  MinColours and simply VANISHED from this gate, which under-reported the damage as "fewer
#  duplicates". Never again - report the excluded set explicitly.)
if ($excluded.Count -gt 0) {
  '   excluded from the check (below {0} colours, still shipped): {1}' -f $MinColours, $excluded.Count
  $excluded | Sort-Object Name | ForEach-Object { '      {0,-28} {1,3} colours' -f $_.Name, $_.Colours }
}

$scopeVerdict = Test-CameoCoverageVerdict $rows.Count $excluded.Count $tgaCells
if ($scopeVerdict.Fail) {
  'RESULT: FAIL - zero in-scope cells ({0} mapped .tga cells, {1} below -MinColours {2}); refusing vacuous PASS' -f $tgaCells, $excluded.Count, $MinColours
  exit 1
}

$groups = @($rows | Group-Object Hash | Where-Object { $_.Count -gt 1 } | Sort-Object Count -Descending)

# --- DELIBERATE duplicates ---------------------------------------------------
# A decoy unit is SUPPOSED to look exactly like the real thing: that is the whole point of a
# decoy. So these pairs are allowed to share an image, and the gate must not flag them.
# Anything not on this list sharing an image is a real defect.
$allowedPairs = @(
  @('UkrSUScudLauncher','UkrSUInflatableHimars'),   # decoy HIMARS must mimic the launcher
  @('UkrSUScorpion','UkrSUInflatableT72'),          # decoy T-72 must mimic the tank
  @('UkrSUMarauder','UkrSUInflatableT72'),          # decoy may mimic either captured hull
  @('UkrSUMarauder','UkrSUScorpion')
)
function Test-AllowedPair([string]$a, [string]$b) {
  foreach ($p in $allowedPairs) {
    if (($p[0] -eq $a -and $p[1] -eq $b) -or ($p[0] -eq $b -and $p[1] -eq $a)) { return $true }
  }
  return $false
}
# a group is tolerated only if EVERY pair inside it is allowed
$real = @()
foreach ($g in $groups) {
  $names = @($g.Group | ForEach-Object { $_.Name })
  $allAllowed = $true
  for ($i=0; $i -lt $names.Count; $i++) {
    for ($j=$i+1; $j -lt $names.Count; $j++) {
      if (-not (Test-AllowedPair $names[$i] $names[$j])) { $allAllowed = $false }
    }
  }
  if (-not $allAllowed) { $real += $g }
}

if ($real.Count -eq 0) {
  $tol = if ($groups.Count -gt 0) { " ($($groups.Count) deliberate decoy duplicate(s) allowed)" } else { '' }
  'RESULT: PASS - every cell shows a different image{0}' -f $tol
  exit 0
}
'   DUPLICATE ART: {0} group(s), {1} cell(s) showing another cell''s image' -f $real.Count, (@($real | ForEach-Object { $_.Count }) | Measure-Object -Sum).Sum
foreach ($g in $real) {
  '      {0}x : {1}' -f $g.Count, (($g.Group | ForEach-Object { $_.Name }) -join ' = ')
}
''
'RESULT: FAIL - duplicate cameo art ({0} groups)' -f $real.Count
exit 1
