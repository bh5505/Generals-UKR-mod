# ApplyPowersWire.ps1 - point each Ukraine template at OUR powers command sets.
#
# THE USER-REPORTED BUG: the General's Powers screen showed GLA powers, because every template
# pointed at SCIENCE_GLA_CommandSetRank1 / Ukraine_SCIENCE_GLA_CommandSetRank3 / ...Rank8.
#
# Verified constraints (from the gameplay package):
#  * All three PurchaseScienceCommandSetRankN fields must name a real set or the panel is BLANK
#    (ControlBar.cpp:189-195).
#  * SCIENCE_GLA must STAY in IntrinsicSciences - Crate.ini:122 binds salvage crates to it via
#    KillerScience and 19 of our objects depend on that. We ADD SCIENCE_Ukr beside it.
param(
  [string]$Ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$l = [System.IO.File]::ReadAllLines($Ini)

$nIntr = 0; $nR1 = 0; $nR3 = 0; $nR8 = 0
for ($i = 0; $i -lt $l.Count; $i++) {
  if ($l[$i] -match '^(\s*IntrinsicSciences\s*=\s*)(.+)$') {
    $pre = $matches[1]; $val = $matches[2]
    if ($val -notmatch 'SCIENCE_Ukr') {
      $l[$i] = $pre + $val.Trim() + ' SCIENCE_Ukr'
      $nIntr++
    }
    continue
  }
  if ($l[$i] -match '^(\s*PurchaseScienceCommandSetRank1\s*=\s*)(\S+)') {
    $l[$i] = $matches[1] + 'Ukraine_SCIENCE_Ukr_CommandSetRank1'
    $nR1++; continue
  }
  if ($l[$i] -match '^(\s*PurchaseScienceCommandSetRank3\s*=\s*)(\S+)') {
    $l[$i] = $matches[1] + 'Ukraine_SCIENCE_Ukr_CommandSetRank3'
    $nR3++; continue
  }
  if ($l[$i] -match '^(\s*PurchaseScienceCommandSetRank8\s*=\s*)(\S+)') {
    $l[$i] = $matches[1] + 'Ukraine_SCIENCE_Ukr_CommandSetRank8'
    $nR8++; continue
  }
}
"IntrinsicSciences lines updated : $nIntr"
"Rank1 fields set to our set    : $nR1"
"Rank3 fields set to our set    : $nR3"
"Rank8 fields set to our set    : $nR8"
if ($Apply) {
  Copy-Item $Ini ($Ini + '.bak-powers') -Force
  [System.IO.File]::WriteAllLines($Ini, $l)
  'APPLIED'
} else { 'DRY RUN' }
