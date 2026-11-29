# AddRadarFix.ps1 - give every Ukraine Command Center a WORKING radar.
#
# MY PREVIOUS ATTEMPT WAS INERT (verified in engine source, then corrected here).
#   UpgradeModule.cpp:130   if( activation.any() && keyMask.any() && !m_upgradeExecuted )
# With no TriggeredBy, activation.any() is FALSE and upgradeImplementation() never runs - so a
# bare "RadarUpgrade" module looks fixed and can never execute. RadarUpgrade.cpp:135 is the only
# place a building calls player->addRadar().
#
# The base game uses a THREE-part pattern (base GLA CC, FactionBuilding.ini:1177-1213):
#   1. Upgrade <name>            - defines the upgrade object
#   2. GrantUpgradeCreate        - grants it when the building is created (so radar is on from the start)
#   3. RadarUpdate               - the radar source itself
#   4. RadarUpgrade TriggeredBy  - the bridge that actually calls addRadar()
#
# We define ONE shared upgrade so all four command centers use it.
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$UpgIni  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Upgrade\UkraineUpgrade.ini',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$targets = @('Ukr_GLACommandCenter', 'Ukr_Zel_UkraineCommandCenter', 'Ukr_Hrom_UkraineCommandCenter', 'Ukr_Melnik_UkraineCommandCenter')

# ---------- 1. define the upgrade ----------
$upgText = @(
  '',
  '; ===== Ukrainian radar unlock - granted by the Command Post at creation =====',
  '; Mirrors base GLA CC (FactionBuilding.ini:1177-1213): GrantUpgradeCreate -> RadarUpgrade/TriggeredBy.',
  'Upgrade Upgrade_UkrRadar',
  '  DisplayName    = UPGRADE:Radar',
  '  Type           = OBJECT',
  '  BuildTime      = 1.0',
  '  BuildCost      = 0',
  '  ButtonImage    = SARadarUpgrade',
  '  ResearchSound  = NoSound',
  'End'
)

# ---------- 2. insert the three modules into each command center ----------
$l = [System.IO.File]::ReadAllLines($Ini)
# strip any previous inert RadarUpgrade attempt so we do not double-add
$clean = New-Object System.Collections.Generic.List[string]
$skipRadar = $false
for ($i = 0; $i -lt $l.Count; $i++) {
  if ($l[$i] -match 'ModuleTag_UkrRadar') {
    # remove this whole block: back up to its opening Behavior line, forward to matching End
    if ($clean.Count -gt 0 -and $clean[$clean.Count - 1] -match 'Ukrainian radar \(added') { $clean.RemoveAt($clean.Count - 1) }
    $skipRadar = $true
    continue
  }
  if ($skipRadar) {
    if ($l[$i] -match '^\s*End\s*$') { $skipRadar = $false }
    continue
  }
  $clean.Add($l[$i])
}

$outLines = New-Object System.Collections.Generic.List[string]
$added = 0
$i = 0
while ($i -lt $clean.Count) {
  if ($clean[$i] -match '^Object\s+(\S+)' -and $targets -contains $matches[1]) {
    while ($i -lt $clean.Count) {
      if ($clean[$i] -match '^End\s*$') {
        $outLines.Add('')
        $outLines.Add('  ; --- Ukrainian radar (AddRadarFix.ps1): definition is Upgrade_UkrRadar ---')
        $outLines.Add('  Behavior = GrantUpgradeCreate ModuleTag_UkrRadarGrant')
        $outLines.Add('    UpgradeToGrant = Upgrade_UkrRadar')
        $outLines.Add('    ExemptStatus   = UNDER_CONSTRUCTION')
        $outLines.Add('  End')
        $outLines.Add('  Behavior = RadarUpdate ModuleTag_UkrRadarUpdate')
        $outLines.Add('    RadarExtendTime = 4000')
        $outLines.Add('  End')
        $outLines.Add('  Behavior = RadarUpgrade ModuleTag_UkrRadar')
        $outLines.Add('    TriggeredBy = Upgrade_UkrRadar')
        $outLines.Add('  End')
        $added++
        $outLines.Add($clean[$i])
        $i++
        break
      }
      $outLines.Add($clean[$i])
      $i++
    }
    continue
  }
  $outLines.Add($clean[$i])
  $i++
}
"command centers with the full radar triple: $added (of $($targets.Count))"

if ($Apply) {
  Copy-Item $Ini ($Ini + '.bak-radarfix') -Force
  Copy-Item $UpgIni ($UpgIni + '.bak-radarfix') -Force
  [System.IO.File]::WriteAllLines($Ini, $outLines)
  Add-Content -Path $UpgIni -Value $upgText
  'APPLIED (upgrade definition appended to UkraineUpgrade.ini)'
} else { 'DRY RUN' }
