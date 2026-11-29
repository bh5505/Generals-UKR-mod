# WireDrones.ps1 - make the signature drones actually buildable.
#
# WHY: the combat package shipped its "unit production sets" as COMMENTED-OUT planning notes
# (UkraineCommandSet.ini:481-511), not live slots. Result: `Ukr_FPVDrone` - the signature unit of a
# drone war - had no construct button in any CommandSet, and neither did `Ukr_SpyDrone`. Both buttons
# exist; neither was wired to a building.
#
# Verified free slots (measured against the live sets):
#   Ukr_GLABarracksCommandSet        uses 1-8, 11-14       -> 9, 10 free
#   Ukr_Melnik_GLABarracksCommandSet uses 1-8, 10-14       -> 9 free
#   *ArmsDealerCommandSet            uses 1,2,4,7-11,13,14 -> 3 free (the retired Radar Van slot)
#
# A duplicate slot number silently overwrites (ControlBar.cpp:722), so conflicts are detected within
# the CURRENT set only and reported instead of overwriting.
param(
  [string]$CsIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$l = [System.IO.File]::ReadAllLines($CsIni)

$plan = @{
  'Ukr_GLABarracksCommandSet'        = @{ 9 = 'Ukr_Command_ConstructUkrFPVDrone' }
  'Ukr_Melnik_GLABarracksCommandSet' = @{ 9 = 'Ukr_Command_ConstructUkrFPVDrone' }
  'Ukr_GLAArmsDealerCommandSet'      = @{ 3 = 'Ukr_Command_ConstructUkrSpyDrone' }
  'Ukr_Zel_GLAArmsDealerCommandSet'  = @{ 3 = 'Ukr_Command_ConstructUkrSpyDrone' }
  'Ukr_Hrom_GLAArmsDealerCommandSet' = @{ 3 = 'Ukr_Command_ConstructUkrSpyDrone' }
}

$out = New-Object System.Collections.Generic.List[string]
$cur = $null
$setStart = 0
$inserted = 0
$conflicts = 0
$i = 0
while ($i -lt $l.Count) {
  $line = $l[$i]
  if ($line -match '^\s*CommandSet\s+(\S+)\s*$') {
    $cur = $matches[1]
    $setStart = $out.Count
    $out.Add($line); $i++
    continue
  }
  if ($cur -and $line -match '^\s*(End|END)\s*$') {
    if ($plan.ContainsKey($cur)) {
      foreach ($slot in ($plan[$cur].Keys | Sort-Object)) {
        $btn = $plan[$cur][$slot]
        $used = $false
        for ($k = $setStart; $k -lt $out.Count; $k++) {
          if ($out[$k] -match ('^\s*' + $slot + '\s*=\s*\S+')) { $used = $true; break }
        }
        if ($used) { "  CONFLICT $cur slot $slot already used - NOT inserting $btn"; $conflicts++; continue }
        $out.Add("    $slot = $btn")
        "  $cur  slot $slot = $btn"
        $inserted++
      }
    }
    $out.Add($line); $cur = $null; $i++
    continue
  }
  $out.Add($line); $i++
}
"slots inserted: $inserted   conflicts: $conflicts  (expected 5 inserted, 0 conflicts)"

if ($Apply) {
  Copy-Item $CsIni ($CsIni + '.bak-wiredrones') -Force
  [System.IO.File]::WriteAllLines($CsIni, $out)
  'APPLIED'
} else { 'DRY RUN' }
