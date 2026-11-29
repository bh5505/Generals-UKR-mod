# FixObjectButtonImages.ps1 - repoint every object-level ButtonImage to the object's own
# SelectPortrait value (same subject, same 1.25 aspect; the engine scales the image rect into
# the button: Display::drawImage draws the mapped-image rect scaled to the destination rect).
#
# Engine proof the field is player-visible:
#   ControlBarCommand.cpp:627   production queue cameo  = productionObject->getButtonImage()
#   ControlBarCommand.cpp:113   transport inventory     = template->getButtonImage()
#   ControlBarStructureInventory.cpp:78  rebuild-hole inventory = template->getButtonImage()
#
# SPLIT-TREE NOTE (2026-11-29): the faction is `Object\Ukr-NNN_*.ini`, one object per file.
# `Object\UkraineFaction.ini` does not exist, so the old hardcoded path made this tool a
# guaranteed `Cannot find path` throw. It now resolves through `tools\IniSource.ps1`.
# One-object-per-file makes the "SelectPortrait first, then ButtonImage" pass-1/pass-2 pairing
# unnecessary as well: both fields are in the same small file, so each ButtonImage is matched to
# the SelectPortrait of the SAME file. Bytes (encoding, BOM, CRLF) are preserved exactly.
param(
  [string]$ObjIni = '',   # optional: Object dir, one Ukr-NNN file, or the retired single file
  [switch]$WhatIf
)
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'IniSource.ps1')
$files = @(Resolve-FactionIni $ObjIni)
if ($files.Count -eq 0) { throw "no faction INI resolved (pass -ObjIni)" }

$total = 0
foreach ($f in $files) {
  $raw = [System.IO.File]::ReadAllText($f)
  $nl = if ($raw -match "`r`n") { "`r`n" } else { "`n" }
  $hadBom = ($raw.Length -gt 0 -and [int]$raw[0] -eq 0xFEFF)
  $body = if ($hadBom) { $raw.Substring(1) } else { $raw }
  $lines = $body -split [regex]::Escape($nl)

  # pass 1: this file's SelectPortrait (one object per file, so there is at most one)
  $port = $null
  foreach ($l in $lines) { if ($l -match '^\s*SelectPortrait\s*=\s*(\S+)') { $port = $matches[1]; break } }

  # pass 2: replace ButtonImage values that are not ours
  $cur = $null
  $n = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^(Object|ObjectReskin)\s+(\S+)') { $cur = $matches[2]; continue }
    if ($lines[$i] -notmatch '^(\s*)ButtonImage\s*=\s*(\S+)') { continue }
    $old = $matches[2]
    if ($old -match '^Ukr') { continue }
    if (-not $port) { '   NO PORTRAIT in ' + (Split-Path -Leaf $f) + ' (ButtonImage=' + $old + ')'; continue }
    $indent = $matches[1]
    if (-not $WhatIf) { $lines[$i] = $indent + 'ButtonImage            = ' + $port }
    '{0,-34} {1} -> {2}' -f $cur, $old, $port
    $n++
  }

  if ($n -gt 0 -and -not $WhatIf) {
    $out = ($lines -join $nl)
    if ($hadBom) { $out = [char]0xFEFF + $out }
    [System.IO.File]::WriteAllText($f, $out, (New-Object System.Text.UTF8Encoding($false)))
    "replaced $n ButtonImage value(s) in $(Split-Path -Leaf $f)"
  }
  $total += $n
}

if ($WhatIf) { "what-if: would replace $total" } else { "replaced $total object-level ButtonImage value(s)" }
