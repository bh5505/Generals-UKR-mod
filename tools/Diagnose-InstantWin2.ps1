# Diagnose-InstantWin2.ps1
# Engine path that silently gives a player NO STARTING BASE (GameLogic.cpp:2018-2024):
#
#   Bool disallowLockedGenerals = TRUE;
#   const GeneralPersona *general = TheChallengeGenerals->getGeneralByTemplateName(pt->getName());
#   Bool startsLocked = general ? !general->isStartingEnabled() : FALSE;
#   if (disallowLockedGenerals && startsLocked)
#       continue;                      // <-- placeNetworkBuildingsForPlayer never runs
#
# A player with no objects is 'defeated' on frame 1 (VictoryConditions: owns zero
# MP_COUNT_FOR_VICTORY objects). If the AI opponent hits this, the human is the only
# alliance alive -> instant "you win".
# So: is any Ukraine PlayerTemplate registered as a Challenge General that starts locked?
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

'=== 1. every file that mentions a Challenge general / GeneralPersona ==='
$hits = Get-ChildItem (Join-Path $root 'mod\uk\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue |
  Select-String -Pattern 'GeneralPersona|ChallengeMode|StartsEnabled|StartsLocked' -List
if ($hits) { $hits | ForEach-Object { '   ' + $_.Path.Replace($root+'\','') } } else { '   none in the overlay' }

''
'=== 2. does the RETAIL tree name the Ukraine templates as challenge generals? ==='
$retailHits = Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI') -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue |
  Select-String -Pattern 'Ukraine' -List
if ($retailHits) { $retailHits | ForEach-Object { '   ' + $_.Path.Replace($root+'\','') + '  (' + $_.Line.Trim() + ')' } } else { '   retail does not mention Ukraine (good)' }

''
'=== 3. ChallengeGenerals.cpp: what is the default for m_bStartsEnabled? ==='
$src = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc'
$cg = Get-ChildItem $src -Recurse -Filter 'ChallengeGenerals.cpp' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($cg) {
  $l = [System.IO.File]::ReadAllLines($cg.FullName)
  for ($i=0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match 'GeneralPersona::GeneralPersona' -or $l[$i] -match 'm_bStartsEnabled') {
      '   L' + ($i+1) + ': ' + $l[$i].Trim()
    }
  }
  ''
  '   --- getGeneralByTemplateName body ---'
  $s = 0
  for ($i=0; $i -lt $l.Count; $i++) { if ($l[$i] -match 'getGeneralByTemplateName') { $s = $i; break } }
  if ($s -gt 0) { for ($i=$s; $i -lt [Math]::Min($s+20,$l.Count); $i++) { '   L'+($i+1)+': '+$l[$i] } }
}
