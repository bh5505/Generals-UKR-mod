# Diagnose-CCDiff.ps1
# The four CommandCenter INIs were all modified at 10:56 today, in the same batch as the
# minefield work. The instant-win bug appeared after that. Diff the current object against the
# newest pre-10:56 whole-faction backup to see exactly what changed.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

$cur = Join-Path $root 'mod\uk\Data\INI\Object\Ukr-005_Ukr_GLACommandCenter.ini'
$curText = [System.IO.File]::ReadAllText($cur)

# candidate backups, newest first
$baks = Get-ChildItem (Join-Path $root 'mod\work') -Recurse -Filter 'UkraineFaction.ini.bak*' -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending
'=== newest whole-faction backups ==='
$baks | Select-Object -First 6 | ForEach-Object { '   {0:MM-dd HH:mm}  {1,10:N0}  {2}' -f $_.LastWriteTime, $_.Length, $_.FullName.Replace($root+'\','') }

# extract the Ukr_GLACommandCenter block from a concatenated backup
function Get-Block([string]$text, [string]$objName) {
  $lines = $text -split "`r?`n"
  $start = -1
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match ('^Object\s+' + [regex]::Escape($objName) + '\s*$')) { $start = $i; break }
  }
  if ($start -lt 0) { return $null }
  $depth = 0
  $out = @()
  for ($i=$start; $i -lt $lines.Count; $i++) {
    $out += $lines[$i]
    if ($lines[$i] -match "^\s*End\s*$") { $depth-- } else { $depth++ }
    if ($i -gt $start -and $depth -eq 0) { break }
  }
  return ($out -join "`n")
}

$bak = $baks | Where-Object { $_.LastWriteTime -lt (Get-Date '2026-11-28 10:00') } | Select-Object -First 1
if (-not $bak) { '   no pre-10:00 backup found'; exit 0 }
''
'=== comparing against: ' + $bak.FullName.Replace($root+'\','') + '  (' + $bak.LastWriteTime.ToString('MM-dd HH:mm') + ')'

$oldBlock = Get-Block ([System.IO.File]::ReadAllText($bak.FullName)) 'Ukr_GLACommandCenter'
if (-not $oldBlock) { '   Ukr_GLACommandCenter not present in that backup'; exit 0 }

$oldLines = $oldBlock -split "`r?`n"
$curLines = $curText -split "`r?`n"
'   old block lines: ' + $oldLines.Count + '   current lines: ' + $curLines.Count

# diff on trimmed lines, order-sensitive
$diff = Compare-Object -ReferenceObject $oldLines -DifferenceObject $curLines -IncludeEqual:$false
if (-not $diff) {
  '   *** IDENTICAL - the 10:56 edit did not change content (comment/whitespace only) ***'
} else {
  '   changed lines: ' + $diff.Count
  $diff | Select-Object -First 60 | ForEach-Object {
    $side = if ($_.SideIndicator -eq '<=') { 'OLD ' } else { 'NEW ' }
    '   {0} {1}' -f $side, $_.InputObject.Trim()
  }
}
