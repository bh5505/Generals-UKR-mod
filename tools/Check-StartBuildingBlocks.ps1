# Check-StartBuildingBlocks.ps1
# AGENTS.md trap: a single mis-indented 'End' closes an INI block early and the engine silently
# drops everything that follows. If the starting building loses its Body/KindOf, the object fails
# to create -> the owning player owns ZERO objects -> defeated on frame 1 -> instant "you win".
#
# Rule: every line that OPENS a block (Object / a "*Module*" header / Behavior / Draw / Body /
# Weapon / Armor upgrade etc.) must be matched by an 'End' at the same indent.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'

$targets = @(
  'Ukr-005_Ukr_GLACommandCenter.ini',
  'Ukr-007_Ukr_Zel_UkraineCommandCenter.ini',
  'Ukr-009_Ukr_Hrom_UkraineCommandCenter.ini',
  'Ukr-011_Ukr_Melnik_UkraineCommandCenter.ini',
  'Ukr-039_Ukr_GLAInfantryWorker.ini'
)

foreach ($t in $targets) {
  $p = Join-Path $objDir $t
  if (-not (Test-Path $p)) { '   MISSING: ' + $t; continue }
  $lines = [System.IO.File]::ReadAllLines($p)

  $depth = 0
  $firstModuleLine = -1
  $kindOfLine = -1
  $bodyLine = -1
  $problems = @()

  for ($i = 0; $i -lt $lines.Count; $i++) {
    $raw = $lines[$i]
    $line = $raw.Trim()
    if ($line -eq '' -or $line.StartsWith(';')) { continue }

    # object-level scalars never open or close a block
    if ($line -match '^\s*End\s*$') { $depth--; if ($depth -lt 0) { $problems += ('L' + ($i+1) + ' extra End (depth<0)') }; continue }

    # a block header: 'Word[Module|Behavior|Draw|Body|Weapon|...] Name ModuleTag_x'
    if ($line -match '^(\w+)\s*=\s*(\w+)\s+ModuleTag_\w+') { $depth++; if ($firstModuleLine -lt 0) { $firstModuleLine = $i+1 }; continue }
    if ($line -match '^(Object|ObjectReskin|Weapon|Armor|MappedImage|PlayerTemplate|SideInfo|SkirmishBuildList|CommandSet|CommandButton|Science|Upgrade|AIData|SpecialPower)\b') { $depth++; continue }
    if ($line -match '^Behavior\s*=\s*\w+') { $depth++; continue }

    if ($line -match '^\s*KindOf\s*=' -and $kindOfLine -lt 0) { $kindOfLine = $i+1 }
    if ($line -match '^\s*Body\s*=' -and $bodyLine -lt 0) { $bodyLine = $i+1 }
  }

  '--- ' + $t + ' ---'
  '   final depth: ' + $depth + $(if ($depth -ne 0) { '   *** UNBALANCED ***' } else { '  (balanced)' })
  '   first module starts at line ' + $firstModuleLine
  '   KindOf at line ' + $kindOfLine + $(if ($kindOfLine -gt 0 -and $firstModuleLine -gt 0 -and $kindOfLine -gt $firstModuleLine) { '   (AFTER first module - check it is outside a block)' } else { '' })
  '   Body   at line ' + $bodyLine
  foreach ($pr in $problems) { '   ' + $pr }
  ''
}
