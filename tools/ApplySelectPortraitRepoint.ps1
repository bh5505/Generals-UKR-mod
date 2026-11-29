# ApplySelectPortraitRepoint.ps1 - apply SelectPortrait repoints that are still on base art.
#
# WHY A SCRIPT AND NOT A HAND EDIT:
#   the faction object INIs are written by more than one agent (one file per object). A hand edit
#   racing another writer loses work silently. This applies ONE exact line transformation, only
#   where the current value still matches the expected old value, and reports every line it
#   touched. Re-running it is a no-op.
#
# SPLIT-TREE NOTE (2026-11-29): the faction is no longer one file. It is `Object\Ukr-NNN_*.ini`,
# one object per file, and `Object\UkraineFaction.ini` does NOT EXIST. This tool used to hardcode
# that dead path, so it would have thrown `Cannot find path` - or, worse, been "fixed" by pointing
# it at a stale `.bak`. It now resolves the faction through `tools\IniSource.ps1`
# (`Resolve-FactionIni`), which is the only supported way to find these files, and edits each
# object file in place. Encoding and line endings are preserved exactly (byte-level: lines are
# split on the file's own newline and rejoined with it).
param(
  [string]$ObjIni = '',     # optional: an Object dir, a single Ukr-NNN file, or the retired single file
  [string]$From = 'SUHole_L',
  [string]$To = 'UkrPortrait_RebuildSite',
  [string[]]$OnlyObjects = @('Ukr_GLAHoleBase','Ukr_Zel_GLAHoleBase','Ukr_Hrom_GLAHoleBase','Ukr_Melnik_GLAHoleBase')
)
$ErrorActionPreference = 'Stop'

# Array CLI args arrive comma-joined; normalise.
if ($OnlyObjects.Count -eq 1 -and $OnlyObjects[0] -match ',') { $OnlyObjects = $OnlyObjects[0] -split ',' }

. (Join-Path $PSScriptRoot 'IniSource.ps1')
$files = @(Resolve-FactionIni $ObjIni)
if ($files.Count -eq 0) { throw "no faction INI resolved (pass -ObjIni)" }

$totalChanged = 0
foreach ($f in $files) {
  $raw = [System.IO.File]::ReadAllText($f)
  $nl = if ($raw -match "`r`n") { "`r`n" } else { "`n" }
  $hadBom = ($raw.Length -gt 0 -and [int]$raw[0] -eq 0xFEFF)
  $body = if ($hadBom) { $raw.Substring(1) } else { $raw }
  $lines = $body -split [regex]::Escape($nl)

  $cur = $null
  $changed = @()
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*Object\s+([^=\s]+)\s*$') { $cur = $matches[1]; continue }
    if ($lines[$i] -match '^(\s*SelectPortrait\s*=\s*)(\S+)(.*)$') {
      $prefix = $matches[1]; $val = $matches[2]; $rest = $matches[3]
      if ($OnlyObjects -notcontains $cur) { continue }
      if ($val -ne $From) { continue }
      $lines[$i] = "$prefix$To$rest"
      $changed += ('{0} {1} (line {2}): {3} -> {4}' -f (Split-Path -Leaf $f), $cur, ($i + 1), $From, $To)
    }
  }

  if ($changed.Count -gt 0) {
    $out = ($lines -join $nl)
    if ($hadBom) { $out = [char]0xFEFF + $out }
    [System.IO.File]::WriteAllText($f, $out, (New-Object System.Text.UTF8Encoding($false)))
    "applied $($changed.Count) change(s) in $(Split-Path -Leaf $f):"
    $changed | ForEach-Object { '  ' + $_ }
    $totalChanged += $changed.Count
  }
}

if ($totalChanged -eq 0) { 'no matching lines - nothing to do (already applied?)' }
else { "total: $totalChanged change(s) across $($files.Count) object file(s)" }
