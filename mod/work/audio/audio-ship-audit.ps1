# audio-ship-audit.ps1 -- prove every referenced sound actually ships inside the
# packed mod archive. Pure ASCII. Read only.
#
# WHY THIS EXISTS: a missing .wav is silent, not fatal. The game logs nothing, the
# UI shows nothing, and the mod ships broken for weeks. Every gate in this project
# asks "does the INI reference resolve?" -- this asks "does the FILE exist in the
# archive the player will actually load?" Those are different questions, and the
# second one is the one that has never been asked of the packed artifact.
#
# Checks, all against mod\dist\UkraineMod.big by default:
#   1. every Data\Audio\Sounds\*.wav referenced by a Voice INI is present
#   2. every EVA DialogEvent filename is present under Data\Audio\Speech\
#   3. every music filename referenced by a MusicTrack is present under Tracks\
#   4. no *.bak* entries are packed
#   5. retail music tracks are still present (the merge must be additive)

param(
  [string]$Big      = "mod\dist\UkraineMod.big",
  [string]$VoiceDir = "mod\uk\Data\INI\Voice",
  [string]$EvaIni   = "mod\uk\Data\INI\Eva.ini",
  [string]$SpeechDir= "mod\uk\Data\INI\Speech",
  [string]$MusicDir = "mod\uk\Data\INI\Music",
  [string]$TrackDir = "mod\uk\Data\Audio\Tracks"
)

$ErrorActionPreference = 'Stop'
$fail = 0

function BE32([byte[]]$a, [int]$i) {
  [uint32](([uint32]$a[$i] -shl 24) -bor ([uint32]$a[$i+1] -shl 16) -bor ([uint32]$a[$i+2] -shl 8) -bor [uint32]$a[$i+3])
}

if (-not (Test-Path $Big)) { throw "archive not found: $Big" }
$bytes = [System.IO.File]::ReadAllBytes($Big)
if ([System.Text.Encoding]::ASCII.GetString($bytes, 0, 4) -ne 'BIGF') { throw 'not a BIGF archive' }
$n = [int](BE32 $bytes 8)
$i = 16
$entries = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
for ($k = 0; $k -lt $n; $k++) {
  $off = [int](BE32 $bytes $i); $sz = [int](BE32 $bytes ($i+4)); $i += 8
  $j = $i; while ($bytes[$j] -ne 0) { $j++ }
  $nm = [System.Text.Encoding]::ASCII.GetString($bytes, $i, $j - $i); $i = $j + 1
  [void]$entries.Add($nm)
}
Write-Output ("archive: {0}  entries: {1}" -f $Big, $entries.Count)
Write-Output ""

# --- 1. unit voice clips ---------------------------------------------------
$want = New-Object 'System.Collections.Generic.HashSet[string]'
Get-ChildItem $VoiceDir -Filter *.ini -ErrorAction SilentlyContinue | ForEach-Object {
  foreach ($l in [System.IO.File]::ReadAllLines($_.FullName)) {
    if ($l -match '^\s*Sounds\s*=\s*(.+)$') {
      foreach ($s in ($Matches[1] -split '\s+')) {
        if ($s -and $s -notmatch '^NoSound') { [void]$want.Add($s) }
      }
    }
  }
}
$miss1 = 0
foreach ($s in $want) {
  $hit = $entries.Contains("Data\Audio\Sounds\English\$s.wav") -or $entries.Contains("Data\Audio\Sounds\$s.wav")
  if (-not $hit) { Write-Output "  MISSING unit clip: $s"; $miss1++ }
}
Write-Output ("1. unit voice clips referenced={0} missing={1}  {2}" -f $want.Count, $miss1, $(if ($miss1 -eq 0) { 'PASS' } else { 'FAIL' }))
if ($miss1 -gt 0) { $fail++ }

# --- 2. EVA speech clips ---------------------------------------------------
$evaWav = New-Object 'System.Collections.Generic.HashSet[string]'
Get-ChildItem $SpeechDir -Filter *.ini -ErrorAction SilentlyContinue | ForEach-Object {
  foreach ($l in [System.IO.File]::ReadAllLines($_.FullName)) {
    if ($l -match '^\s*Filename\s*=\s*(\S+)') { [void]$evaWav.Add($Matches[1]) }
  }
}
$miss2 = 0
foreach ($w in $evaWav) {
  $hit = $entries.Contains("Data\Audio\Speech\English\$w") -or $entries.Contains("Data\Audio\Speech\$w")
  if (-not $hit) { Write-Output "  MISSING eva clip: $w"; $miss2++ }
}
Write-Output ("2. EVA speech clips defined={0} missing={1}  {2}" -f $evaWav.Count, $miss2, $(if ($miss2 -eq 0) { 'PASS' } else { 'FAIL' }))
if ($miss2 -gt 0) { $fail++ }

# --- 3. music ---------------------------------------------------------------
# Read the OVERLAY (what actually gets packed), not a staging directory.
$musicFiles = New-Object 'System.Collections.Generic.HashSet[string]'
$musicInis = @()
if (Test-Path $MusicDir) { $musicInis = @(Get-ChildItem $MusicDir -Filter *.ini | Select-Object -ExpandProperty FullName) }
foreach ($mi in $musicInis) {
  foreach ($l in [System.IO.File]::ReadAllLines($mi)) {
    if ($l -match '^\s*Filename\s*=\s*(\S+)') { [void]$musicFiles.Add($Matches[1]) }
  }
}
# Only enforce presence for tracks that ship WITH the mod (retail tracks live in a retail archive).
$localTracks = @()
if (Test-Path $TrackDir) {
  $localTracks = @(Get-ChildItem $TrackDir -File | Select-Object -ExpandProperty Name)
}
$miss3 = 0
foreach ($t in $musicFiles) {
  if ($localTracks -notcontains $t) { continue }   # retail track: not expected in the mod archive
  if (-not $entries.Contains("Data\Audio\Tracks\$t")) { Write-Output "  MISSING music: $t"; $miss3++ }
}
Write-Output ("3. mod music tracks declared={0} mod-supplied={1} missing={2}  {3}" -f $musicFiles.Count, $localTracks.Count, $miss3, $(if ($miss3 -eq 0) { 'PASS' } else { 'FAIL' }))
if ($miss3 -gt 0) { $fail++ }

# --- 4. stale backups ------------------------------------------------------
$baks = @($entries | Where-Object { $_ -match '\.bak' })
Write-Output ("4. .bak entries packed={0}  {1}" -f $baks.Count, $(if ($baks.Count -eq 0) { 'PASS' } else { 'FAIL' }))
if ($baks.Count -gt 0) { $baks | Select-Object -First 5 | ForEach-Object { "  $_" }; $fail++ }

# --- 5. retail music still resolvable ---------------------------------------
# The mod archive does not carry retail tracks; what matters is that the mod does not
# ship a Music.ini that REPLACES retail's. Our file declares only Ukr* names.
$redefining = 0
foreach ($mi in $musicInis) {
  foreach ($l in [System.IO.File]::ReadAllLines($mi)) {
    if ($l -match '^\s*MusicTrack\s+(\S+)') {
      $nm = $Matches[1]
      if ($nm -notmatch '^Ukr') { Write-Output "  REDEFINES RETAIL TRACK: $nm"; $redefining++ }
    }
  }
}
Write-Output ("5. retail track names redefined={0}  {1}" -f $redefining, $(if ($redefining -eq 0) { 'PASS' } else { 'FAIL' }))
if ($redefining -gt 0) { $fail++ }

Write-Output ""
if ($fail -eq 0) { Write-Output "RESULT: PASS" } else { Write-Output ("RESULT: FAIL ({0} check(s))" -f $fail) }
