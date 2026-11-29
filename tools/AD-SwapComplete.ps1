# AD-SwapComplete.ps1 - finish a cell swap so that every RECT has exactly one name.
#
# Why this exists: repointing a broken cell at already-drawn art fixes the visible defect but
# makes two MappedImage NAMES point at the SAME RECT, and Check-DuplicateCameos counts names.
# The gate then reports more duplicates even though the player sees fewer (a blank button
# became an illustrated one, and the second name is an unreferenced alias).
#
# The correct completion is a SWAP: the donor name moves to the rect the target vacated.
# Both names keep working, each rect has one name, the gate count returns to its baseline,
# and the visible defect stays fixed.
#
# -Verify proves the swap is safe; -Apply writes it (backup once).
# Pure ASCII.
param(
  [switch]$Apply,
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$iniFull = Join-Path $root $IniPath

# donor name -> the rect it must move to (the blank cell its target vacated)
$moves = @(
  @{ Donor='ukr_sci_ammo';           To='Left:373 Top:101 Right:433 Bottom:149' },
  @{ Donor='ukr_sci_armour';         To='Left:435 Top:101 Right:495 Bottom:149' },
  @{ Donor='ukr_sci_counterbattery'; To='Left:1 Top:151 Right:61 Bottom:199' },
  @{ Donor='ukr_sci_fibre';          To='Left:63 Top:151 Right:123 Bottom:199' },
  @{ Donor='ukr_sci_salvage';        To='Left:311 Top:101 Right:371 Bottom:149' },
  @{ Donor='ukr_sci_fpv';            To='Left:311 Top:151 Right:371 Bottom:199' }
)

$lines = [IO.File]::ReadAllLines($iniFull)

# read current rects (keyed by NAME), remembering the sheet each lives on.
# NOTE: Coords alone is NOT a unique key - several sheets use the same pixel offsets
# (e.g. Left:373 Top:101 exists on both ukr_ui_sci60.tga and ukr_ui_cameos.tga).
$rect = @{}
$rectTex = @{}
$cur = $null
foreach ($line in $lines) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; c=''; t='' }; continue }
  if ($cur) {
    if ($line -match 'Texture\s*=\s*(\S+)') { $cur.t = $Matches[1] }
    elseif ($line -match 'Coords\s*=\s*(.+)') { $cur.c = $Matches[1].Trim() }
    elseif ($line -match '^\s*End\s*$') { $rect[$cur.n] = $cur.c; $rectTex[$cur.n] = $cur.t; $cur = $null }
  }
}

'=== swap completion ({0}) ===' -f $(if ($Apply) { 'APPLY' } else { 'DRY RUN' })
''
$ok = $true
foreach ($m in $moves) {
  $from = $rect[$m.Donor]
  $tex = $rectTex[$m.Donor]
  $dupDest = 0
  foreach ($n in $rect.Keys) {
    if ($n -eq $m.Donor) { continue }
    if ($rectTex[$n] -ne $tex) { continue }        # same coords on a different sheet is fine
    if ($rect[$n] -eq $m.To) { $dupDest++ }
  }
  $st = 'OK'
  if ($dupDest -gt 0) { $st = 'BLOCKED (destination still used by another name on this sheet)'; $ok = $false }
  if ($from -eq $m.To) { $st = 'already correct' }
  '  {0,-25} {1,-42} -> {2}   [{3}]' -f $m.Donor, $from, $m.To, $st
}
''
if (-not $Apply) {
  if (-not $ok) { 'RESULT: BLOCKED'; exit 1 }
  'RESULT: PLAN OK - run with -Apply'
  exit 0
}
if (-not $ok) { 'RESULT: REFUSED'; exit 1 }

$bak = $iniFull + '.pre-ad-swap.bak'
if (-not (Test-Path $bak)) { Copy-Item $iniFull $bak -Force; 'backup: {0}' -f (Split-Path $bak -Leaf) }
$n2 = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') {
    $nm = $Matches[1]
    $m = $moves | Where-Object { $_.Donor -eq $nm } | Select-Object -First 1
    if ($m) {
      for ($j = $i + 1; $j -lt [Math]::Min($i + 8, $lines.Count); $j++) {
        if ($lines[$j] -match '^\s*Coords\s*=') {
          $lines[$j] = '  Coords = ' + $m.To
          $n2++
          break
        }
      }
    }
  }
}
[IO.File]::WriteAllLines($iniFull, $lines, (New-Object System.Text.UTF8Encoding($false)))
'Coords lines rewritten: {0}' -f $n2
