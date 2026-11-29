# Patch-SkirmishScripts.ps1
# THE INSTANT-WIN FIX.
#
# ROOT CAUSE (proven - see mod\work\INSTANT-WIN-SOLVED.md):
#   Our patched maps add teamSkirmishUkraine* teams, but SidesList::prepareForMP_or_Skirmish
#   DISCARDS all map teams when the map's script lists are empty (SidesList.cpp:519-522
#   `m_skirmishTeamrec.clear()`), then re-reads teams from data\Scripts\SkirmishScripts.scb.
#   ParseTeamsDataChunk only accepts a team whose owner is a known skirmish side
#   (SidesList.cpp:467), and that file contains teams for the 12 STOCK factions and NONE for
#   Ukraine. So the AI player's setDefaultTeam() finds no "teamSkirmishUkraine<idx>", its
#   m_defaultTeam stays null, newObject() silently rebinds the Command Centre to the NEUTRAL
#   team (Object.cpp:316), and Player::hasAnyObjects() is false -> defeated on frame 1.
#
# FIX: append four team dicts to the ScriptTeams chunk of SkirmishScripts.scb.
#
# FORMAT (verified by parsing the file): "CkMp", i32 tocCount, then tocCount * {u8 len, ascii, u32 id},
#   then a flat stream of chunks {u32 id, u16 ver, i32 size, payload}. ScriptTeams (id 101) payload is
#   a flat sequence of Dicts with no leading count. Dict = u16 pairCount, then per pair
#   u32 (keyId<<8 | type) + value; type 0=BOOL(1B) 1=INT(4B) 2=REAL(4B) 3=ASCII(u16 len+bytes).
#
# Reversible: a .bak is written next to the output.
param(
  [string]$InScb,
  [string]$OutScb,
  [switch]$Verify,
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent

if (-not $InScb) {
  $InScb = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\Data\Scripts\SkirmishScripts.scb'
}
if (-not $OutScb) {
  $OutScb = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb'
}

# the four teams we must add
$wantSides = @('SkirmishUkraine','SkirmishUkraineZelenskyy','SkirmishUkraineHrom','SkirmishUkraineMelnyk')

# key ids from the TOC (verified)
$K_teamName = 102
$K_teamOwner = 103
$K_teamIsSingleton = 104
$K_exportWithScript = 105

function Read-Toc([byte[]]$b) {
  $n = [BitConverter]::ToInt32($b,4)
  $p = 8
  $map = @{}
  for ($i=0; $i -lt $n; $i++) {
    $len = $b[$p]; $p++
    $name = [System.Text.Encoding]::ASCII.GetString($b,$p,$len); $p += $len
    $id = [BitConverter]::ToUInt32($b,$p); $p += 4
    $map[$name] = $id
  }
  return @{ Map=$map; Count=$n; End=$p }
}
function New-TeamDict([string]$name, [string]$owner) {
  $ms = New-Object System.IO.MemoryStream
  $w = New-Object System.IO.BinaryWriter($ms)
  $w.Write([uint16]4)
  # teamName
  $w.Write([uint32](($K_teamName -shl 8) -bor 3)); $s=[System.Text.Encoding]::ASCII.GetBytes($name)
  $w.Write([uint16]$s.Length); $w.Write($s)
  # teamOwner
  $w.Write([uint32](($K_teamOwner -shl 8) -bor 3)); $s=[System.Text.Encoding]::ASCII.GetBytes($owner)
  $w.Write([uint16]$s.Length); $w.Write($s)
  # teamIsSingleton = 1
  $w.Write([uint32](($K_teamIsSingleton -shl 8) -bor 0)); $w.Write([byte]1)
  # exportWithScript = 1
  $w.Write([uint32](($K_exportWithScript -shl 8) -bor 0)); $w.Write([byte]1)
  $w.Flush()
  return $ms.ToArray()
}

$b = [System.IO.File]::ReadAllBytes($InScb)
if ([System.Text.Encoding]::ASCII.GetString($b,0,4) -ne 'CkMp') { throw 'not a CkMp file' }
$toc = Read-Toc $b
'   toc entries: ' + $toc.Count

# ---- locate the ScriptTeams chunk ----
$p = $toc.End
$chunkStart = -1; $chunkSize = -1
while ($p -le $b.Length - 10) {
  $id = [BitConverter]::ToUInt32($b,$p)
  $ver = [BitConverter]::ToUInt16($b,$p+4)
  $size = [BitConverter]::ToInt32($b,$p+6)
  if ($id -gt 200 -or $size -lt 0 -or ($p+10+$size) -gt $b.Length) { throw ("malformed chunk at $p id=$id size=$size") }
  if ($id -eq 101) { $chunkStart = $p; $chunkSize = $size; break }
  $p += 10 + $size
}
if ($chunkStart -lt 0) { throw 'ScriptTeams chunk (id 101) not found' }
'   ScriptTeams at ' + $chunkStart + '  size ' + $chunkSize

$dataStart = $chunkStart + 10
$dataEnd = $dataStart + $chunkSize

# ---- walk existing dicts, remembering where they end ----
$q = $dataStart
$dicts = @()
while ($q -lt $dataEnd) {
  $ds = $q
  $pairs = [BitConverter]::ToUInt16($b,$q); $q += 2
  $name = ''; $owner = ''
  for ($i=0; $i -lt $pairs; $i++) {
    $word = [BitConverter]::ToUInt32($b,$q); $q += 4
    $kid = $word -shr 8; $type = $word -band 0xFF
    switch ($type) {
      0 { $q += 1 }
      1 { $q += 4 }
      2 { $q += 4 }
      3 { $l = [BitConverter]::ToUInt16($b,$q); $q += 2; if ($kid -eq $K_teamName) { $name = [System.Text.Encoding]::ASCII.GetString($b,$q,$l) }; if ($kid -eq $K_teamOwner) { $owner = [System.Text.Encoding]::ASCII.GetString($b,$q,$l) }; $q += $l }
      4 { $l = [BitConverter]::ToUInt16($b,$q); $q += 2; $q += $l }
      default { throw ("unknown dict type $type at $q") }
    }
  }
  if ($q -gt $dataEnd) { throw 'dict walk overran the chunk' }
  $dicts += [pscustomobject]@{ Start=$ds; End=$q; Name=$name; Owner=$owner }
}
'   existing team dicts: ' + $dicts.Count
$dicts | Where-Object { $_.Name -like '*Skirmish*' } | Select-Object -First 4 | ForEach-Object { '      ' + $_.Name + '  owner=' + $_.Owner }

# ---- which are missing? ----
$existingOwners = @($dicts | ForEach-Object { $_.Owner } | Sort-Object -Unique)
$missing = @($wantSides | Where-Object { $existingOwners -notcontains $_ })
'   missing Ukraine owners: ' + $missing.Count
$missing | ForEach-Object { '      ' + $_ }

if ($Verify) {
  if ($missing.Count -eq 0) { 'RESULT: PASS - all four Ukraine teams present'; exit 0 }
  'RESULT: FAIL - {0} Ukraine team(s) missing from SkirmishScripts.scb' -f $missing.Count
  exit 1
}

if (-not $Apply) {
  '   DRY RUN - pass -Apply to write'
  'RESULT: DRYRUN'
  exit 0
}

# ---- build the new payload: existing dicts verbatim + our four appended ----
$ms = New-Object System.IO.MemoryStream
$w = New-Object System.IO.BinaryWriter($ms)
$w.Write($b, $dataStart, ($dataEnd - $dataStart))
foreach ($side in $missing) {
  $d = New-TeamDict ('team' + $side) $side
  $w.Write($d, 0, $d.Length)
}
$w.Flush()
$newPayload = $ms.ToArray()
'   new ScriptTeams payload: ' + $newPayload.Length + ' (was ' + $chunkSize + ')'

# ---- splice: head + new chunk header + payload + tail ----
$out = New-Object System.IO.MemoryStream
$ow = New-Object System.IO.BinaryWriter($out)
$ow.Write($b, 0, $chunkStart)                     # everything before the chunk
$ow.Write([uint32]101); $ow.Write([uint16][BitConverter]::ToUInt16($b,$chunkStart+4))
$ow.Write([int32]$newPayload.Length)
$ow.Write($newPayload, 0, $newPayload.Length)
$ow.Write($b, $dataEnd, ($b.Length - $dataEnd))   # everything after
$ow.Flush()
$result = $out.ToArray()

# NOTE: offset 4 of a CkMp file is the TOC ENTRY COUNT, not an archive size.
# Do NOT patch it - overwriting it destroys the TOC walk. Verified against the original:
#   43 6b 4d 70 | 94 00 00 00  ->  "CkMp" then u32 148 = 148 TOC entries.

New-Item -ItemType Directory -Path (Split-Path $OutScb -Parent) -Force | Out-Null
if (Test-Path $OutScb) { Copy-Item $OutScb ($OutScb + '.bak') -Force }
[System.IO.File]::WriteAllBytes($OutScb, $result)
'   wrote ' + $OutScb + '  (' + $result.Length + ' bytes)'
'DONE'
