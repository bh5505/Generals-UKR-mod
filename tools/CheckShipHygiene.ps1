# CheckShipHygiene.ps1 - nothing that is not mod data may ship inside the .big.
#
# WHY THIS EXISTS:
#   `DeployMod.ps1` packs EVERY file under mod\uk into UkraineMod.big. During the v0.7 combat work,
#   26 `*.bak*` editor backups had accumulated under mod\uk\Data\INI and were therefore shipped to the
#   player. That is not merely untidy - it is actively dangerous:
#     * every extra file is loaded by the engine, and a stale backup with a valid path CAN shadow or
#       duplicate a live definition (the QA lead read a stale `ukrainefaction.ini.bak-combat` out of the
#       .big and briefly "confirmed" a corruption that did not exist in the live entry);
#     * `ApplyCombatPackage.ps1` derived its replacement blocks from a `.bak`, so a backup literally
#       became source input.
#
# RULE: under mod\uk, only real mod data may exist. Anything matching the patterns below fails.
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk'
)
$ErrorActionPreference = 'Stop'

$allowedExt = @('.ini', '.w3d', '.tga', '.dds', '.wav', '.csf', '.bmp', '.txt', '.wnd', '.scb', '.mp3')
# .wnd: GenPowersShortcutBarUkr.wnd (v2.7); .scb: Data\Scripts\SkirmishScripts.scb carries the four
# Ukraine team dicts - the instant-win fix (2026-11-28).
#
# .mp3 added 2026-11-29. Two real music tracks landed (Data\Audio\Tracks\UKR_Theme.mp3,
# UKR_Score.mp3) and this gate flagged them as UNEXPECTED FILE TYPE, i.e. it would block a deploy of
# our own legitimate music. .mp3 is NOT a new extension for this engine: retail ships SEVEN of them,
# inside MusicZH.big (index-walked directly: entries = 8, extensions = .mp3x7 + .secx1). The engine's
# own music loader consumes them, and Data\INI\Music\UkrMusic.ini binds them by name
# ("Filename = UKR_Theme.mp3" / "Filename = UKR_Score.mp3"). Allow-listing .mp3 therefore restores
# parity with the retail tree instead of loosening the rule: if retail ships it, flagging it is a
# false positive. The junk-name patterns below still apply, so "x.mp3.bak" is still caught.
# B-04 2026-11-28: .map added. A map packet landed 22 Maps\<name>\<name>.map files in the ship tree
# at 03:30 and this gate reported all 22 as "UNEXPECTED FILE TYPE", which would block a deploy.
# These are NOT junk: all 22 carry the "CkMp" signature, which IS the engine map container
# (tools\PatchMapSides.ps1:14-16 documents it, and the engine reads it via DataChunk.cpp). The
# retail maps in mod\work\maptest\stock start "EAR\0" and are re-saved by WorldBuilder into CkMp.
# Shipping maps is a deliberate product decision (skirmish map availability), not an accident.
# The junk-name checks below still apply to .map, so a Maps\x.bak.map is still caught.
$allowedExt += '.map'
# Known not-ship extensions stay rejected: a map must be .map, never .map.bak or a bare chunk dump.
# patterns that are never legitimate ship content
$badName = @('\.bak', '\.orig', '\.old', '~$', '\.tmp$', '\.pre-', '\.save$', '\.rej$', '\.swp$')

$files = @(Get-ChildItem $ShipDir -Recurse -File)
$fails = New-Object System.Collections.Generic.List[string]

foreach ($f in $files) {
  $rel = $f.FullName.Replace((Resolve-Path $ShipDir).Path + '\', '')
  foreach ($p in $badName) {
    if ($f.Name -match $p) { $fails.Add(('EDITOR BACKUP/JUNK  {0}' -f $rel)); break }
  }
  if ($allowedExt -notcontains $f.Extension.ToLower() -and $f.Name -notmatch '\.ini$') {
    $fails.Add(('UNEXPECTED FILE TYPE  {0}' -f $rel))
  }
  if ($f.Length -eq 0) { $fails.Add(('EMPTY FILE            {0}' -f $rel)) }
}

''
'=== CheckShipHygiene summary ==='
"files in ship tree : $($files.Count)"
"failures           : $($fails.Count)"
$fails | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
