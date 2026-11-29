# AddRadar.ps1 - give every Ukraine Command Post a radar, and fix the dead Radar Van slots.
#
# TWO PROBLEMS BEING FIXED TOGETHER:
#  1. The faction has NO radar source (RadarUpdate = 0, RadarUpgrade = 0 in the whole overlay).
#     The only radar was the Arms Dealer's slot 3, which built base GLAVehicleRadarVan (Side = GLA).
#  2. The text pass removed that dead button, leaving 3 command sets pointing at a non-existent
#     button - which throws INI_INVALID_DATA and fails the WHOLE mod load.
#
# FIX: a CommandCenter-based radar is correct for this engine and needs no new art or object.
# Confirmed pattern from the base game (GLAVehicle.ini:5928):
#     Behavior = RadarUpgrade ModuleTag_05
#       TriggeredBy = Upgrade_GLARadar
#     End
# GrantUpgradeCreate is how the upgrade is granted; with no TriggeredBy the radar is simply always on,
# which is what a Command Post should do.
param(
  [string]$Ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$CsIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

# ---------- part 1: radar on every command center ----------
$l = [System.IO.File]::ReadAllLines($Ini)
$targets = @('Ukr_GLACommandCenter', 'Ukr_Zel_UkraineCommandCenter', 'Ukr_Hrom_UkraineCommandCenter', 'Ukr_Melnik_UkraineCommandCenter')

$outLines = New-Object System.Collections.Generic.List[string]
$added = 0
$i = 0
while ($i -lt $l.Count) {
  if ($l[$i] -match '^Object\s+(\S+)' -and $targets -contains $matches[1]) {
    $objName = $matches[1]
    # copy through until this object's terminating 'End' at column 0
    while ($i -lt $l.Count) {
      if ($l[$i] -match '^End\s*$') {
        # insert our radar module just before the object closes
        $outLines.Add('')
        $outLines.Add('  ; --- Ukrainian radar (added by AddRadar.ps1; base pattern GLAVehicle.ini:5928) ---')
        $outLines.Add('  Behavior          = RadarUpgrade ModuleTag_UkrRadar')
        $outLines.Add('  End')
        $added++
        $outLines.Add($l[$i])
        $i++
        break
      }
      $outLines.Add($l[$i])
      $i++
    }
    continue
  }
  $outLines.Add($l[$i])
  $i++
}
"radar modules added to command centers: $added (of $($targets.Count) expected)"

# ---------- part 2: remove the dead Radar Van button references ----------
$cs = [System.IO.File]::ReadAllLines($CsIni)
$removed = 0
for ($k = 0; $k -lt $cs.Count; $k++) {
  if ($cs[$k] -match '^\s*\d+\s*=\s*Ukr_Command_ConstructGLAVehicleRadarVan\s*$') {
    $cs[$k] = '; slot retired: built base GLA radar van; radar now comes from the Command Post'
    $removed++
  }
}
"dead Radar Van slots retired: $removed"

if ($Apply) {
  Copy-Item $Ini ($Ini + '.bak-radar') -Force
  Copy-Item $CsIni ($CsIni + '.bak-radar') -Force
  [System.IO.File]::WriteAllLines($Ini, $outLines)
  [System.IO.File]::WriteAllLines($CsIni, $cs)
  'APPLIED'
} else { 'DRY RUN' }
