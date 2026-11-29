# RepointBuildingCameos.ps1 - the 9 building buttons must show the SAME picture as their portrait.
#
# WHY THIS EXISTS (found by VerifyPortraitMatchesCameo, r = 0.03-0.21):
#   The portrait pass redrew nine building portraits because their base art is GLA architecture -
#   a mosque with a dome and a minaret for the Command Centre, the GLA Palace, a desert tunnel mound
#   with a fighter standing in it, a masked insurgent for the AA site. That fixed the PORTRAIT window.
#
#   It did not fix the BUILD BUTTON for the same object, which still pointed at the graded base
#   photograph. So clicking "build Command Centre" showed a mosque and then, on selection, a civic
#   building. Two different pictures for one object is worse than either alone, and it is a defect I
#   introduced by treating the two fields independently.
#
#   The fix is a one-line ButtonImage repoint per building onto the portrait MappedImage. The 60x48
#   button then draws the 120x96 portrait cell DESCENDED Y - the engine simply stretches the rect to
#   the button, so a 120x96 image in a 60x48 hole is a clean 2x downsample. That is the right way
#   round: the sharp 120x96 art is the source, and the button is the downscale.
#
#   Only these 9 are touched. The other 66 buttons keep their existing 60x48 cameos - ordinary
#   hardware cameos are photographs and their portraits are the same render, so they already agree.
param(
  [string]$BtnDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton'
)
$ErrorActionPreference = 'Stop'

# object -> the portrait image that already shows the right picture
# NOTE the faction variants: Ukr_Zel_Ukr_Hrom_/Ukr_Melnik_ objects build the SAME buildings, so their
# buttons must point at the SAME art. Missing them is how the first pass left three buttons showing
# the old GLA-architecture cameo while the object they build showed a civic building.
$map = @{
  'Ukr_GLACommandCenter'       = 'UkrPortrait_CmdCenter'
  'Ukr_Zel_UkraineCommandCenter'  = 'UkrPortrait_CmdCenter'
  'Ukr_Hrom_UkraineCommandCenter' = 'UkrPortrait_CmdCenter'
  'Ukr_Melnik_UkraineCommandCenter' = 'UkrPortrait_CmdCenter'
  'Ukr_GLABarracks'            = 'UkrPortrait_Barracks'
  'Ukr_Melnik_GLABarracks'     = 'UkrPortrait_Barracks'
  'Ukr_GLAArmsDealer'          = 'UkrPortrait_ArmourPlant'
  'Ukr_Zel_GLAArmsDealer'      = 'UkrPortrait_ArmourPlant'
  'Ukr_Hrom_GLAArmsDealer'     = 'UkrPortrait_ArmourPlant'
  'Ukr_GLASupplyStash'         = 'UkrPortrait_AidDepot'
  'Ukr_GLABlackMarket'         = 'UkrPortrait_VolunteerCentre'
  'Ukr_GLAPalace'              = 'UkrPortrait_OfficersHouse'
  'Ukr_GLAStingerSite'         = 'UkrPortrait_IglaPost'
  'Ukr_GLATunnelNetwork'       = 'UkrPortrait_Pidpillia'
  'Ukr_HimarsBattery'          = 'UkrPortrait_Himars'
}

$changed = @()
foreach ($f in (Get-ChildItem $BtnDir -Filter *.ini)) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $ob = $null; $dirty = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*CommandButton\s+(\S+)') { $cur = $matches[1]; $ob = $null; continue }
    if ($s -match '^\s*Object\s*=\s*(\S+)') { $ob = $matches[1]; continue }
    if ($s -match '^(\s*ButtonImage\s*=\s*)(\S+)(.*)$' -and $ob -and $map.ContainsKey($ob)) {
      $prefix = $matches[1]; $old = $matches[2]; $rest = $matches[3]
      $new = $map[$ob]
      if ($old -ne $new) {
        $lines[$i] = "$prefix$new$rest"
        $changed += ('{0}: {1} -> {2}' -f $cur, $old, $new)
        $dirty = $true
      }
    }
  }
  if ($dirty) { [System.IO.File]::WriteAllLines($f.FullName, $lines, (New-Object System.Text.UTF8Encoding($false))) }
}
if ($changed.Count -eq 0) { 'no changes (already applied?)' }
else { "repointed $($changed.Count) building button(s):"; $changed | ForEach-Object { '  ' + $_ } }
