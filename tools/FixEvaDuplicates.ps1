# FixEvaDuplicates.ps1 - remove duplicate SideSounds blocks inside each EvaEvent.
#
# WHY (user-reported, 2026-11-27): "after the airfield was built, the audio file just kept going on
# repeat, saying the same thing over and over". Measured: 42 of 49 EvaEvent blocks list each side
# TWICE - 91 `Side = Ukraine` blocks across 49 events (49 + 42 duplicates). The engine plays every
# matching SideSounds, so a duplicate queues the same clip twice back to back. That is the repeat.
#
# CAUSE: `FixEvaFragment.ps1` injected four SideSounds groups (Ukraine / Zelenskyy / Hrom / Melnyk) per
# event, and the pre-fix base already had some, so both survived. The earlier premature-`End` fix
# re-balanced nesting but did not deduplicate.
#
# RULE: inside each EvaEvent, keep only the LAST SideSounds block for each distinct `Side =` value.
# Last wins in INI_LOAD_OVERWRITE, so dropping earlier ones cannot change the resulting audio except to
# stop it playing twice. Blocks whose Side is not duplicated are untouched.
param(
  [string]$Ini    = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Eva.ini',
  [string]$Backup = 'C:\Users\libby\Default Project\mod\work\eva-backup-dupfix',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$lines = [System.IO.File]::ReadAllLines($Ini)

# index of EvaEvent header lines
$events = @()
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*EvaEvent\s+(\S+)') { $events += @{ Name = $matches[1]; Line = $i } }
}
"events: $($events.Count)"

# ---- find SideSounds blocks: a SideSounds line opens, its next End closes ----
$blocks = @()   # @{Open; Close; Side; Line}
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*SideSounds\s*$') {
    $j = $i + 1
    while ($j -lt $lines.Count -and $lines[$j] -notmatch '^\s*End\s*$') { $j++ }
    if ($j -ge $lines.Count) { break }
    $side = ''
    for ($k = $i + 1; $k -lt $j; $k++) {
      if ($lines[$k] -match '^\s*Side\s*=\s*(\S+)') { $side = $matches[1]; break }
    }
    $blocks += @{ Open = $i; Close = $j; Side = $side; Line = ($i + 1) }
    $i = $j
  }
}
"SideSounds blocks: $($blocks.Count)"

# ---- for each SideSounds, which EvaEvent is it inside? ----
foreach ($b in $blocks) {
  $ev = $null
  for ($k = $events.Count - 1; $k -ge 0; $k--) { if ($events[$k].Line -lt $b.Open) { $ev = $events[$k]; break } }
  if ($ev) { $b.Event = $ev.Name }
}

# ---- mark earlier duplicates for removal ----
$remove = @{}
$seen = @{}
foreach ($b in ($blocks | Sort-Object Open)) {
  if (-not $b.Side) { continue }
  $key = $b.Event + '|' + $b.Side
  if ($seen.ContainsKey($key)) { $remove[$b.Open] = $b }   # earlier duplicate -> drop
  else { $seen[$key] = $b }
}
"earlier duplicate blocks to drop: $($remove.Count)"

if (-not $Apply) {
  $removed = @($blocks | Where-Object { $remove.ContainsKey($_.Open) })
  "DRY RUN: would drop these SideSounds blocks:"
  $removed | Select-Object -First 12 | ForEach-Object { '   L{0}  {1}  Side = {2}' -f $_.Line, $_.Event, $_.Side }
  exit 0
}

New-Item -ItemType Directory -Force $Backup | Out-Null
Copy-Item $Ini (Join-Path $Backup 'Eva.ini') -Force

$out = New-Object System.Collections.Generic.List[string]
$i = 0
while ($i -lt $lines.Count) {
  if ($remove.ContainsKey($i)) {
    # skip from the SideSounds line through its closing End
    $i = $remove[$i].Close + 1
    continue
  }
  $out.Add($lines[$i])
  $i++
}
[System.IO.File]::WriteAllLines($Ini, $out)
"written: $($out.Count) lines (was $($lines.Count), dropped $($lines.Count - $out.Count))"
