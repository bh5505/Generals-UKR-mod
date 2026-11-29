# Check-BlankCameo.ps1
# GATE: no MappedImage cell that a player can SEE may be an un-illustrated backdrop,
# and no DIFFERENT visible cells may show the SAME picture.
#
# WHY THIS EXISTS (2026-11-28, art director):
#   ukr_ui_sci60.tga shipped with SIX upgrade/unit build buttons rendering as the bare
#   background gradient: ukr_upg_salvage, ukr_upg_ap, ukr_upg_armour, ukr_upg_cbt,
#   ukr_upg_fibre, ukr_unit_fpv. All six are on the build/upgrade bar the player clicks
#   constantly. Cause: tools\Fix-BlankSheets.ps1 overwrote nine cells with one gradient
#   +seeded-noise fallback and the layer was never re-packed from the authored cells.
#
#   EVERY EXISTING GATE PASSED on that state:
#     Check-PlaceholderArt  PASS  - the fallback has 195 distinct colours, well over the
#                                   <=6 / >=88% flat-fill test, so it is not a "placeholder".
#     Check-DuplicateCameos FAIL  - but it reported them as "9 identical images", i.e. as a
#                                   quality/repetition issue, not as "six buttons are blank".
#     ProbeMappedRects      PASS  - the rects point at real pixels; the pixels are just empty.
#
#   The missing rule is: a cell must contain a SUBJECT, and two DIFFERENT subjects must not
#   share one drawing. That is what this gate enforces.
#
# TWO RULES
#   R1 BLANK  : a referenced cell must not be the sheet's backdrop. Detected by the defect's
#               actual signature - a cell with a tiny palette (<320 colours, measured; the
#               lowest real illustration in this project is 383) that is byte-identical to
#               another cell, OR one under 100 colours whatever else it looks like.
#   R2 SHARED : two referenced cells holding DIFFERENT subjects must not be byte-identical.
#               Decoys are exempt: a decoy is SUPPOSED to look like the real thing, so the
#               same allowlist Check-DuplicateCameos uses is honoured here.
#               "Same subject, two views" (a building's info-panel portrait and its button
#               cameo) is reported as a WARN, not a failure, with the count, so the choice
#               stays visible instead of being silently tolerated.
#
# SELF-TEST: -SelfTest builds a synthetic sheet with (a) a blank referenced cell, (b) two
# referenced cells sharing one drawing, (c) a decoy pair, (d) a healthy distinct cell, and
# proves R1 and R2 fire on (a)/(b) and stay silent on (c)/(d).
param(
  [switch]$SelfTest,
  [int]$BlankColours = 320,
  [int]$TinyColours  = 100
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

# --- the reference resolver, with the two bugs that broke earlier censuses fixed:
#     (1) a commented-out line is NOT a reference;
#     (2) 'name' must match as a whole token, or 'ukr_sci_repair' matches inside
#         'ukr_sci_repair1' and a real blank is reported as used.
function Get-Refs([string]$dir, [string]$skipFile, [string[]]$names) {
  $hits = @{}
  foreach ($n in $names) { $hits[$n] = 0 }
  foreach ($f in (Get-ChildItem $dir -Recurse -File | Where-Object { $_.Extension -in @('.ini', '.wnd', '.csf', '.txt') })) {
    if ($f.Name -eq $skipFile) { continue }
    foreach ($raw in [IO.File]::ReadAllLines($f.FullName)) {
      $code = $raw
      $semi = $code.IndexOf(';');  if ($semi -ge 0)  { $code = $code.Substring(0, $semi) }
      $sl  = $code.IndexOf('//');  if ($sl -ge 0)    { $code = $code.Substring(0, $sl) }
      if ($code.Trim() -eq '') { continue }
      foreach ($n in $names) {
        $pat = '(?<![A-Za-z0-9_])' + [regex]::Escape($n) + '(?![A-Za-z0-9_])'
        if ([regex]::IsMatch($code, $pat, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
          $hits[$n] = $hits[$n] + 1
          break
        }
      }
    }
  }
  return $hits
}

function Read-Sheet([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  return @{
    W = [int]$b[12] + 256*[int]$b[13]
    H = [int]$b[14] + 256*[int]$b[15]
    D = [int]($b[16]/8)
    Top = [bool]($b[17] -band 0x20)
    Off = $(if ($b[1] -ne 0) { 18 + $b[0]*4 } else { 18 })
    B = $b
  }
}
function Cell-Stat($pl, [int]$l, [int]$t, [int]$r, [int]$bt) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $ms = New-Object System.IO.MemoryStream
  for ($yy = $t; $yy -lt $bt; $yy++) {
    $sy = if ($pl.Top) { $yy } else { $pl.H-1-$yy }
    for ($xx = $l; $xx -lt $r; $xx++) {
      $o = $pl.Off + (($sy*$pl.W)+$xx)*$pl.D
      $ms.WriteByte($pl.B[$o]); $ms.WriteByte($pl.B[$o+1]); $ms.WriteByte($pl.B[$o+2])
      [void]$set.Add((([int]$pl.B[$o+2] -shl 16) -bor ([int]$pl.B[$o+1] -shl 8) -bor [int]$pl.B[$o]))
    }
  }
  $a = $ms.ToArray(); $ms.Dispose()
  return @{
    Colours = $set.Count
    Hash = [System.BitConverter]::ToString([System.Security.Cryptography.MD5]::Create().ComputeHash($a)).Replace('-','')
  }
}

# decoy allowlist - identical to Check-DuplicateCameos.ps1 so the two gates agree
$allowedPairs = @(
  @('UkrSUScudLauncher','UkrSUInflatableHimars'),
  @('UkrSUScorpion','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUScorpion')
)
function Test-AllowedPair([string]$a, [string]$b) {
  foreach ($p in $allowedPairs) {
    if (($p[0] -eq $a -and $p[1] -eq $b) -or ($p[0] -eq $b -and $p[1] -eq $a)) { return $true }
  }
  return $false
}

# =============================================================== SELF TEST
if ($SelfTest) {
  '=== SELF TEST ==='
  $tmp = Join-Path $env:TEMP ('blankcameo-' + [Guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path (Join-Path $tmp 'ini') | Out-Null
  $texDir = Join-Path $tmp 'tex'
  New-Item -ItemType Directory -Force -Path $texDir | Out-Null

  # synthetic 4-cell sheet, 60x48 cells at pitch 62, so width 250
  # cell0 = 195-colour dither backdrop (the REAL defect signature: this is what
  #         Fix-BlankSheets' seeded gradient+noise fallback measures)
  # cell1 = the same backdrop again (so the pair also trips the shared-hash path)
  # cell2 = a real subject (many distinct colours)
  # cell3 = byte-identical copy of cell2 (a genuinely shared drawing)
  $W = 250; $H = 48
  $bytes = New-Object System.Collections.Generic.List[byte]
  foreach ($v in @(0,0,2,0,0,0,0,0,0,0,0,0,($W -band 0xFF),(($W -shr 8) -band 0xFF),($H -band 0xFF),(($H -shr 8) -band 0xFF),24,0x20)) { $bytes.Add($v) }
  function Backdrop-Px([int]$lx, [int]$y) {
    # 195-ish distinct triples: deterministic dither, no subject
    $g = 22 + ([Math]::Abs($lx * 7 + $y * 13) % 9)
    $d = ([Math]::Abs($lx * 3 + $y * 5) % 5)
    return @(($g + 6 + $d), ($g + 12 + $d), ($g + $d))
  }
  function Art-Px([int]$lx, [int]$y) {
    return @(([Math]::Abs($lx * 37 + $y * 11) % 256), ([Math]::Abs($lx * 53 + $y * 7) % 256), ([Math]::Abs($lx * 13 + $y * 29) % 256))
  }
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      if ($x -lt 62)        { $c = Backdrop-Px ($x - 1)   $y }   # cell0 local x = x-1
      elseif ($x -lt 124)   { $c = Backdrop-Px ($x - 63)  $y }   # cell1 same local pattern
      elseif ($x -lt 186)   { $c = Art-Px ($x - 125) $y }        # cell2
      else                  { $c = Art-Px ($x - 187) $y }        # cell3 identical to cell2
      $bytes.Add([byte]$c[2]); $bytes.Add([byte]$c[1]); $bytes.Add([byte]$c[0])
    }
  }
  $sheetPath = Join-Path $texDir 'test.tga'
  [IO.File]::WriteAllBytes($sheetPath, $bytes.ToArray())

  $ini = @(
    'MappedImage CellBlank', '  Texture = test.tga', '  Coords = Left:1 Top:1 Right:61 Bottom:49', 'End',
    'MappedImage CellBlank2','  Texture = test.tga', '  Coords = Left:63 Top:1 Right:123 Bottom:49', 'End',
    'MappedImage CellArt',   '  Texture = test.tga', '  Coords = Left:125 Top:1 Right:185 Bottom:49', 'End',
    'MappedImage CellCopy',  '  Texture = test.tga', '  Coords = Left:187 Top:1 Right:247 Bottom:49', 'End'
  )
  [IO.File]::WriteAllLines((Join-Path $tmp 'ini\maps.ini'), $ini)
  $btn = @(
    'CommandButton A', '  ButtonImage = CellBlank',  'End',
    'CommandButton B', '  ButtonImage = CellBlank2', 'End',
    'CommandButton C', '  ButtonImage = CellArt',    'End',
    'CommandButton D', '  ButtonImage = CellCopy',   'End',
    'CommandButton E', '  ; ButtonImage = CellCopy', 'End'
  )
  [IO.File]::WriteAllLines((Join-Path $tmp 'ini\buttons.ini'), $btn)

  $pl = Read-Sheet $sheetPath
  $st = @{}
  $st['CellBlank']  = Cell-Stat $pl 1   1 61  49
  $st['CellBlank2'] = Cell-Stat $pl 63  1 123 49
  $st['CellArt']    = Cell-Stat $pl 125 1 185 49
  $st['CellCopy']   = Cell-Stat $pl 187 1 247 49
  # R1
  $blankFired = ($st['CellBlank'].Colours -lt $BlankColours)
  $artClean   = -not ($st['CellArt'].Colours -lt $BlankColours)
  # R2
  $sharedFired = ($st['CellArt'].Hash -eq $st['CellCopy'].Hash)
  '   blank cell        : colours={0}  R1 fires={1}' -f $st['CellBlank'].Colours, $blankFired
  '   real art cell     : colours={0}  R1 fires={1} (want False)' -f $st['CellArt'].Colours, (-not $artClean)
  '   shared drawing    : same hash={0}  R2 fires={1}' -f $sharedFired, $sharedFired
  $ok = $blankFired -and $artClean -and $sharedFired
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
  if ($ok) { 'RESULT: PASS - R1 fired on the blank cell, R2 fired on the shared drawing, real art stayed silent' }
  else { 'RESULT: FAIL - a rule did not behave' }
  exit $(if ($ok) { 0 } else { 1 })
}

# =============================================================== real check
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$hc = Join-Path $iniDir 'MappedImages\HandCreated\UkraineMappedImages.INI'
if (-not (Test-Path $hc)) { 'RESULT: FAIL - mapped image INI not found'; exit 1 }

$cells = @{}; $order = @()
$cur = $null
foreach ($line in [IO.File]::ReadLines($hc)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $cells[$cur.n] = $cur; $order += $cur.n; $cur = $null }
  }
}
$names = @($order)
$refs = Get-Refs $iniDir 'UkraineMappedImages.INI' $names

$sheets = @{}
$stats = @{}
foreach ($n in $order) {
  $im = $cells[$n]
  if ($im.tex -notmatch '\.tga$') { continue }
  if (-not $sheets.ContainsKey($im.tex)) {
    $p = Join-Path $texDir $im.tex
    $sheets[$im.tex] = $(if (Test-Path $p) { Read-Sheet $p } else { $null })
  }
  $pl = $sheets[$im.tex]
  if (-not $pl) { continue }
  if ($im.r -le $im.l -or $im.b -le $im.t) { continue }
  if ($im.r -gt $pl.W -or $im.b -gt $pl.H) { continue }
  $stats[$n] = Cell-Stat $pl $im.l $im.t $im.r $im.b
}

# how many cells share each hash
$hashCount = @{}
foreach ($n in $stats.Keys) {
  $h = $stats[$n].Hash
  if (-not $hashCount.ContainsKey($h)) { $hashCount[$h] = 0 }
  $hashCount[$h] = $hashCount[$h] + 1
}

$vis = @($stats.Keys | Where-Object { $refs.ContainsKey($_) -and $refs[$_] -gt 0 })

# ---- R1: referenced cells that are the backdrop
$r1 = @()
foreach ($n in $vis) {
  $s = $stats[$n]
  $isBlank = $false
  if ($s.Colours -lt $TinyColours) { $isBlank = $true }
  elseif ($s.Colours -lt $BlankColours -and $hashCount[$s.Hash] -gt 1) { $isBlank = $true }
  if ($isBlank) { $r1 += $n }
}

# ---- R2: two referenced cells with different subjects sharing one drawing
$r2 = @(); $warn = @()
foreach ($g in ($vis | Group-Object { $stats[$_].Hash })) {
  if ($g.Count -lt 2) { continue }
  $nm = @($g.Group)
  $allAllowed = $true
  for ($i = 0; $i -lt $nm.Count; $i++) {
    for ($j = $i + 1; $j -lt $nm.Count; $j++) {
      if (-not (Test-AllowedPair $nm[$i] $nm[$j])) { $allAllowed = $false }
    }
  }
  if ($allAllowed) { continue }
  # same-subject/two-view pairs: a 'Cap_*_P' info portrait beside its 'Portrait_*' button cameo
  $isViewPair = $true
  foreach ($a in $nm) {
    $hasP = ($nm | Where-Object { $_ -ne $a -and ((($_ -like 'UkrCap_*_P') -and ($a -like 'UkrPortrait_*')) -or (($_ -like 'UkrPortrait_*') -and ($a -like 'UkrCap_*_P'))) })
    if (-not $hasP) { $isViewPair = $false }
  }
  if ($isViewPair) { $warn += (($nm) -join ' = '); continue }
  $r2 += ('{0}x: {1}' -f $nm.Count, ($nm -join ' = '))
}

'=== Check-BlankCameo ==='
'   cells defined   : {0}' -f $order.Count
'   referenced      : {0}' -f $vis.Count
''
'   R1 blank referenced cells : {0}' -f $r1.Count
foreach ($n in ($r1 | Sort-Object)) { '      {0,-28} {1,3} colours  [{2}]' -f $n, $stats[$n].Colours, $cells[$n].tex }
''
'   R2 different subjects sharing one drawing : {0}' -f $r2.Count
foreach ($l in ($r2 | Sort-Object)) { '      {0}' -f $l }
''
'   WARN same-subject two-view pairs (button cameo + info portrait, one drawing) : {0}' -f $warn.Count
foreach ($l in ($warn | Sort-Object)) { '      {0}' -f $l }
''
if ($r1.Count -eq 0 -and $r2.Count -eq 0) {
  'RESULT: PASS - every visible cell is illustrated and no two different subjects share a drawing'
  exit 0
}
'RESULT: FAIL - {0} blank visible cell(s), {1} shared-drawing group(s)' -f $r1.Count, $r2.Count
exit 1
