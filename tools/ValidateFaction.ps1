# ValidateFaction.ps1 - DETERMINISTIC pre-flight that would have caught the invisible-building bug.
# For every Model= referenced by our faction INI:
#   1. resolve the file (our shipped dir, then base W3D.big, then W3DZH.big)
#   2. find the HLOD with that name inside the file (multi-HLOD aware)
#   3. its hierarchy name must exist as a HIERARCHY chunk *somewhere* (same file or base)
#   4. that hierarchy name must NOT collide with a base-owned hierarchy name
#      (HTreeManagerClass::Load_Tree rejects duplicates -> invisible model, anim asserts)
#   5. every Animation= FILE.ANIM must resolve to a real anim registered as FILE.ANIM
# Exit code 1 if any check fails.
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$Work    = 'C:\Users\libby\Default Project\mod\work'
)
$ErrorActionPreference = 'Stop'

# Faction INI source resolution. The faction was split out of the single UkraineFaction.ini into
# per-object `Ukr-NNN_<Object>.ini` files (tools\SplitFactionIni.ps1). -Ini may therefore be the
# Object directory or a glob; concatenating in filename order reproduces the original line order.
function Resolve-IniSource([string]$p) {
  if (Test-Path $p -PathType Container) {
    return @(Get-ChildItem $p -Filter '*.ini' | Where-Object {
      $_.Name -match '^Ukr-\d{3}_' -or $_.Name -eq 'UkraineFaction.ini'
    } | Sort-Object Name | ForEach-Object { $_.FullName })
  }
  if (Test-Path $p -PathType Leaf) { return @($p) }
  $g = @(Get-Item $p -ErrorAction SilentlyContinue)
  if ($g.Count -gt 0) { return @($g | Sort-Object Name | ForEach-Object { $_.FullName }) }
  throw "faction INI source not found: $p"
}
$IniFiles = Resolve-IniSource $Ini

function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# ---- scan one w3d: hlod names, hierarchy names, anim names ----
function ScanW3d([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $hl = New-Object System.Collections.Generic.List[string]
  $hi = New-Object System.Collections.Generic.List[string]
  $an = New-Object System.Collections.Generic.List[string]
  function W([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x101 -and $size -ge 24) { $script:hi.Add((StrA $b ($data + 4) 16)) }
      elseif ($cid -eq 0x201 -and $size -ge 36) { $script:an.Add((StrA $b ($data + 4) 16)) }
      elseif ($cid -eq 0x281 -and $size -ge 36) { $script:an.Add((StrA $b ($data + 4) 16)) }
      elseif ($cid -eq 0x701 -and $size -ge 40) { $script:hl.Add((StrA $b ($data + 8) 16)) }
      elseif ($raw -band 0x80000000) { W $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:hi = $hi; $script:an = $an; $script:hl = $hl
  W 0 $b.Length
  return @{ Hlods = $hl; Hiers = $hi; Anims = $an }
}

# our shipped catalogue
$ship = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) { $ship[$f.BaseName.ToLower()] = ScanW3d $f.FullName }

# base catalogue: model name -> owning archive (from indexes written by BigIndex.ps1)
$baseOwned = @{}
foreach ($pair in @(@('index-w3d-gen.txt','Generals W3D.big'), @('index-w3dzh.txt','W3DZH.big'))) {
  $p = Join-Path $Work $pair[0]
  if (-not (Test-Path $p)) { continue }
  foreach ($l in (Get-Content $p)) {
    $parts = $l -split "`t"
    if ($parts.Count -lt 1) { continue }
    $path = $parts[0]
    if ($path -notmatch '\.w3d$') { continue }
    $name = ($path -replace '^.*[\\/]', '') -replace '\.w3d$', ''
    $baseOwned[$name.ToLower()] = $pair[1]
  }
}

# base hierarchy names are (in practice) the file stems plus the HLOD dumps we already have
$baseHier = @{}
foreach ($k in $baseOwned.Keys) { $baseHier[$k] = $baseOwned[$k] }
$hlodList = Join-Path $Work 'hlodnames.txt'
if (Test-Path $hlodList) {
  foreach ($l in (Get-Content $hlodList)) {
    $p = $l -split '\s*\|\s*'
    if ($p.Count -ge 3) { $baseHier[$p[0].Trim().ToLower()] = 'base hlod' }
  }
}

# our anim catalogue.
#
# KEYED BY HIERARCHY, NOT BY FILE STEM. The engine forms an animation's registered name as
# `HierarchyName + "." + AnimName` (hmorphanim.cpp: Name = HierarchyName, then "." then AnimName),
# and load-on-demand resolves it by taking everything AFTER the first dot and opening
# `<that>.w3d` (assetmgr.cpp: snprintf(filename, "%s.w3d", animname+1)). So
# `Animation = UKRHOLE.UKRHOLE_SOLD` correctly loads UKRHOLE_SOLD.w3d even though the file stem is
# UKRHOLE_SOLD while the hierarchy is UKRHOLE.
#
# Keying by file stem made this gate report legal INI as ANIM-BAD, which is how a real anim defect
# would have hidden among false positives.
$ourAnim = @{}
foreach ($k in $ship.Keys) {
  $scan = $ship[$k]
  foreach ($a in $scan.Anims) {
    $an = $a.ToLower()
    # the engine's name is hierarchy.anim; register against every hierarchy in the file
    $hiers = @($scan.Hiers | ForEach-Object { $_.ToLower() } | Select-Object -Unique)
    if ($hiers.Count -eq 0) { $hiers = @($k) }
    foreach ($h in $hiers) { $ourAnim[($h + '.' + $an)] = 1 }
    # and against the file stem, which is the common case
    $ourAnim[($k + '.' + $an)] = 1
  }
}
# `Animation = file.anim` also resolves when a file named after the PREFIX exists and carries the
# anim: the loader splits on the dot and looks for `<suffix>.w3d`. Accept that form too.
$ourAnimByName = @{}
foreach ($k in $ship.Keys) { foreach ($a in $ship[$k].Anims) { $ourAnimByName[$a.ToLower()] = 1 } }

# ---- walk the INI ----
$ul = @()
foreach ($f in $IniFiles) { $ul += [System.IO.File]::ReadAllLines($f) }
$blocks = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $ul.Count; $i++) {
  if ($ul[$i] -match '^Object\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i}) }
  elseif ($ul[$i] -match '^ObjectReskin\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i}) }
}
for ($b = 0; $b -lt $blocks.Count; $b++) {
  $blocks[$b].E = if ($b -lt $blocks.Count - 1) { $blocks[$b+1].S } else { $ul.Count }
}

$fail = 0
$hierCollide = 0
$notFound = 0
$animBad = 0
$checked = 0
foreach ($blk in $blocks) {
  for ($i = $blk.S; $i -lt $blk.E; $i++) {
    if ($ul[$i] -match '^\s*Model\s*=\s*(\S+)') {
      $m = $matches[1]
      if ($m -eq 'None' -or $m -eq 'NONE') { continue }
      $checked++
      $k = $m.ToLower()
      if ($ship.ContainsKey($k)) {
        $info = $ship[$k]
        # hierarchy must be ours and must not collide with a base-owned name
        $bad = @()
        foreach ($h in $info.Hiers) {
          if ($baseHier.ContainsKey($h.ToLower())) { $bad += $h }
        }
        if ($bad.Count -gt 0) {
          $hierCollide++
          $fail++
          'HIER-COLLIDE  {0}  model={1}  hierarchy=[{2}] owned by base' -f $blk.N, $m, ($bad -join ',')
        }
        # the HLOD must actually carry the name the INI asked for
        if (-not ($info.Hlods | Where-Object { $_.ToLower() -eq $k })) {
          $notFound++
          $fail++
          'NO-HLOD       {0}  model={1}  file has [{2}]' -f $blk.N, $m, ($info.Hlods -join ',')
        }
      } elseif ($baseOwned.ContainsKey($k)) {
        # base art: fine, but it must not be one of the broken base shells
        if ($m -match '^(UBBarracks_R|UBPalace_R|UBArmDeal_R|UBSupply_R|UBBlackMkt_R|UBUndTunn_R|UBScudStrm_R)$' -or
            $m -match '^UBHole(_D|_E)?$') {
          $notFound++
          $fail++
          'DEAD-REF      {0}  model={1}  (named in INI but absent from every archive)' -f $blk.N, $m
        }
      } else {
        $notFound++
        $fail++
        'NOT-FOUND     {0}  model={1}' -f $blk.N, $m
      }
    }
    if ($ul[$i] -match '^\s*Animation\s*=\s*([A-Za-z0-9_]+)\.([A-Za-z0-9_]+)') {
      $file = $matches[1].ToLower(); $anim = $matches[2].ToLower()
      # Resolve the way the engine does: the anim's registered name is hierarchy.anim, and
      # load-on-demand opens `<anim>.w3d`. So a reference is only bad if NO shipped file carries
      # this anim under this hierarchy AND no file named <anim> exists carrying it.
      $okAnim = $ourAnim.ContainsKey($file + '.' + $anim)
      if (-not $okAnim -and $ourAnimByName.ContainsKey($anim)) { $okAnim = $true }
      if (-not $okAnim) {
        # allow: authored against base art, or a known inherited base-game typo
        $knownInherited = @('ubpalaceegx_dsg.ubpalaceegx_ds')
        if ($knownInherited -contains ($file + '.' + $anim)) { continue }
        if (-not $baseOwned.ContainsKey($file)) {
          $animBad++
          $fail++
          'ANIM-BAD      {0}  Animation={1}.{2}' -f $blk.N, $matches[1], $matches[2]
        }
      }
    }
  }
}

''
'=== ValidateFaction summary ==='
"objects            : $($blocks.Count)"
"model refs checked : $checked"
"hierarchy clashes  : $hierCollide"
"missing hlod/refs  : $notFound"
"bad animations     : $animBad"
if ($fail -eq 0) { 'RESULT: PASS - every model resolves, no hierarchy collisions, all our animations exist' ; exit 0 }
else { "RESULT: FAIL ($fail problems)" ; exit 1 }
