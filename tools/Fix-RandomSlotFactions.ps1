# Fix-RandomSlotFactions.ps1
# ROOT-CAUSE FIX for the dead-AI / instant-win bug. No side-budget trade needed.
#
# THE BUG (proven in INSTANT-WIN-ROOTCAUSE.md):
#   GameLogic::populateRandomSideAndColor (GameLogic.cpp:706-737) builds the Random pool from every
#   PlayerTemplate that has a non-empty StartingBuilding, and explicitly SKIPS any template whose
#   ChallengeGenerals GeneralPersona says StartsEnabled = No:
#
#       const GeneralPersona *general = TheChallengeGenerals->getGeneralByTemplateName(ptTest->getName());
#       Bool startsLocked = general ? !general->isStartingEnabled() : FALSE;
#       if (disallowLockedGenerals && startsLocked) continue;      // <-- the lever
#
#   FactionGLAToxinGeneral and FactionGLAStealthGeneral have StartsEnabled = yes, so they enter the
#   Random pool. But our map patch retired their skirmish sides (rewritten to UkraineHrom /
#   UkraineMelnyk) to fit four Ukraine generals under MAX_PLAYER_COUNT = 16. A Random roll that
#   lands on either one then hits Player::initFromDict (Player.cpp:805-818), finds no skirmish side
#   for that Side, and sets forceHuman = true -> the "CPU Easy" slot becomes a PASSIVE HUMAN.
#
#   Result: an AI that builds nothing and attacks nothing (the user's exact report), and in the
#   extreme no functioning opposition -> instant victory.
#
# THE FIX: set StartsEnabled = no for exactly those two personas. They are removed from the Random
# pool, so no roll can land on a faction without a skirmish side.
#
#   * Humans can STILL pick Toxin and Stealth (the lobby does not consult StartsEnabled for the
#     human's own slot; Player.cpp:822-860 takes scripts from the civilian side).
#   * All 12 stock factions stay baked. No Ukraine general is lost. MAX_PLAYER_COUNT is untouched.
#
# This is strictly better than the side-budget trade in SIDES-BUDGET.md: it costs nothing.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$srcFlu  = Join-Path $root 'mod\work\inizzh\Data\INI\ChallengeMode.ini'
$destDir = Join-Path $root 'mod\uk\Data\INI'
$dest    = Join-Path $destDir 'ChallengeMode.ini'
$bkDir   = Join-Path $root 'mod\work\art\backup-randomslot'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null

if (-not (Test-Path $srcFlu)) { throw "source ChallengeMode.ini not found: $srcFlu" }

$targets = @('FactionGLAToxinGeneral','FactionGLAStealthGeneral')

$lines = [System.IO.File]::ReadAllLines($srcFlu)
$current = ''
$changed = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*PlayerTemplate\s*=\s*(\S+)') { $current = $matches[1] }
  if ($targets -contains $current -and $lines[$i] -match '^(\s*StartsEnabled\s*=\s*)yes\s*$') {
    $lines[$i] = $matches[1] + 'no'
    $changed++
    Write-Output ("   {0}: StartsEnabled yes -> no" -f $current)
  }
  if ($lines[$i] -match '^\s*END\s*$' -and $current -ne '') { $current = '' }
}

if ($changed -eq 0) { throw "no StartsEnabled lines were changed - the file shape differs from expectation" }
Write-Output ("   changed $changed line(s)")

# write the overlay copy (this is what gets packed)
[System.IO.File]::WriteAllLines($dest, $lines, [System.Text.UTF8Encoding]::new($false))
Write-Output ("   wrote overlay: " + $dest)

# verify by re-reading
$check = [System.IO.File]::ReadAllLines($dest)
$cur = ''
$ok = 0
for ($i = 0; $i -lt $check.Count; $i++) {
  if ($check[$i] -match '^\s*PlayerTemplate\s*=\s*(\S+)') { $cur = $matches[1] }
  if ($targets -contains $cur -and $check[$i] -match '^\s*StartsEnabled\s*=\s*no\s*$') { $ok++ }
  if ($check[$i] -match '^\s*END\s*$') { $cur = '' }
}
Write-Output ("   verified StartsEnabled=no for $ok of " + $targets.Count + " target factions")
if ($ok -ne $targets.Count) { throw 'verification failed' }
'DONE'
