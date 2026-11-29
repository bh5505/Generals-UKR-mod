# Patch-ScriptsPlayers.ps1 - THE ACTUAL FRAME-1 FIX for the AI side.
#
# THE DEFECT
#   A Ukraine template in a COMPUTER slot dies in 7-9 seconds with "victory". Measured, four cells:
#     Ukraine vs Ukraine-Hrom AI   -> victory @ 00:00:09   (the user's own config)
#     USA     vs Ukraine-Hrom AI   -> victory @ 00:00:07   (rules out the human's army)
#     Ukraine vs GLA-Demolition AI -> LIVE, clock running  (control)
#     USA     vs GLA-Demolition AI -> LIVE, clock running  (control)
#   So the eliminated entity is the AI, and the ONLY variable that predicts it is "a Ukraine template
#   in a computer slot".
#
# THE MECHANISM (Player.cpp, verified)
#   SkirmishScripts.scb chunk 98 ("ScriptsPlayers") is the player-name list that binds map sides to
#   script lists. ParsePlayersDataChunk (SidesList.cpp:435-452) format is:
#       int32 readDicts   (version >= 2 only)
#       int32 numNames
#       per name: u16 len + ASCII chars
#   prepareForMP_or_Skirmish (SidesList.cpp:519-560) matches each name against the map's skirmish
#   sides; a name with no matching side is DISCARDED, and a side with no matching name gets NO
#   ScriptList.
#   Then Player::init (Player.cpp:856-863):
#       if (!found) { DEBUG_CRASH(...) } else {
#           ...
#           ScriptList *scripts = TheSidesList->getSkirmishSideInfo(skirmishNdx)
#                                     ->getScriptList()->duplicateAndQualify(...);   // UNGUARDED
#   The human branch at Player.cpp:809 DOES null-check. The AI branch does NOT. So a Ukraine AI slot
#   dereferences a null ScriptList - which is the crash/abort path documented in AI-UKRAINE-PHASE2.md
#   section 2 - and the player is left with no objects, which is the frame-1 defeat.
#
#   Our list had 14 names and NONE of them were Ukraine sides. That is the whole bug.
#
# THE SLOT PROBLEM, AND WHY THIS IS EXACTLY A SWAP
#   MAX_PLAYER_COUNT = 16 (GameCommon.h:108) and ParsePlayersDataChunk breaks at that count
#   (SidesList.cpp:444). The list already holds 14. A patched map bakes 15 sides.
#   But the list still names `SkirmishGLAToxinGeneral` and `SkirmishGLAStealthGeneral`, and THOSE SIDES
#   ARE NO LONGER ON ANY PATCHED MAP - they were replaced by the Ukraine entries during the map patch
#   (see GLA-SIDE-TRADE-MEASURED.md). They are dead names that can never match.
#   So the fix is a pure SWAP: two dead names out, two live Ukraine sides in. Count unchanged at 14,
#   no overflow, and every one of the 15 map sides now matches a name except the one that must not.
#
#   Which two? The AI slot picks a side by its PlayerTemplate `Side`. All four Ukraine sides are
#   equivalent in that room, so Zelenskyy and Hrom are bound (they are the AI-facing generals in the
#   test matrix) and the base faction + Melnyk are left for a future pass if the cap ever moves.
#
# SAFETY
#   * Dry run by default, -Apply to write.
#   * Round-trip verified: TOC count, every chunk header, chunk 98 re-parsed to exactly the intended
#     name list, and every OTHER chunk byte-identical (this tool must not touch teams or scripts).
#   * .bak written.
param(
  [string]$InScb  = '',
  [string]$OutScb = '',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $InScb)  { $InScb  = Join-Path $root 'mod\uk\Data\Scripts\SkirmishScripts.scb' }
if (-not $OutScb) { $OutScb = $InScb }

# dead names -> live Ukraine sides
$swapOut = @('SkirmishGLAToxinGeneral','SkirmishGLAStealthGeneral')
$swapIn  = @('SkirmishUkraineZelenskyy','SkirmishUkraineHrom')

function Get-Chunks {
  param([byte[]]$Bytes)
  if ([System.Text.Encoding]::ASCII.GetString($Bytes,0,4) -ne 'CkMp') { throw 'not a CkMp file' }
  $tocCount = [BitConverter]::ToInt32($Bytes,4)
  $p = 8
  for ($i=0; $i -lt $tocCount; $i++) {
    $len = $Bytes[$p]; $p++
    $p += $len
    $p += 4
  }
  $chunks = New-Object System.Collections.Generic.List[object]
  $cursor = $p
  while ($cursor -le $Bytes.Length - 10) {
    $cid = [BitConverter]::ToUInt32($Bytes,$cursor)
    $cver = [BitConverter]::ToUInt16($Bytes,$cursor+4)
    $csz  = [BitConverter]::ToInt32($Bytes,$cursor+6)
    if ($cid -gt 500 -or $csz -lt 0 -or ($cursor+10+$csz) -gt $Bytes.Length) { throw "malformed chunk at $cursor" }
    $chunks.Add([pscustomobject]@{ Id=$cid; Ver=$cver; Header=$cursor; Data=$cursor+10; Size=$csz; End=$cursor+10+$csz })
    $cursor += 10 + $csz
  }
  return [pscustomobject]@{ TocCount=$tocCount; Chunks=$chunks }
}

function Read-PlayerNames {
  param([byte[]]$Bytes, [object]$Chunk)
  $q = $Chunk.Data
  $readDicts = 0
  if ($Chunk.Ver -ge 2) { $readDicts = [BitConverter]::ToInt32($Bytes,$q); $q += 4 }
  $num = [BitConverter]::ToInt32($Bytes,$q); $q += 4
  $names = New-Object System.Collections.Generic.List[string]
  for ($i=0; $i -lt $num; $i++) {
    $len = [int][BitConverter]::ToUInt16($Bytes,$q); $q += 2
    $names.Add([System.Text.Encoding]::ASCII.GetString($Bytes,$q,$len)); $q += $len
  }
  if ($q -ne $Chunk.End) { throw "chunk 98 did not consume exactly its payload ($q vs $($Chunk.End))" }
  return [pscustomobject]@{ ReadDicts=$readDicts; Names=$names }
}

function New-PlayerNamesPayload {
  param([int]$ReadDicts, [object[]]$Names)
  $ms = New-Object System.IO.MemoryStream
  $w  = New-Object System.IO.BinaryWriter($ms)
  if ($ReadDicts -ne $null -and $Script:IncludeReadDicts) { $w.Write([int32]$ReadDicts) }
  $w.Write([int32]$Names.Count)
  foreach ($n in $Names) {
    $b = [System.Text.Encoding]::ASCII.GetBytes($n)
    $w.Write([uint16]$b.Length); $w.Write($b)
  }
  $w.Flush()
  return $ms.ToArray()
}

# ------------------------------------------------------------------------------------------------
$bytes = [System.IO.File]::ReadAllBytes($InScb)
$info  = Get-Chunks -Bytes $bytes
'   TOC entries          : ' + $info.TocCount
'   chunks               : ' + $info.Chunks.Count
$c98 = $info.Chunks | Where-Object { $_.Id -eq 98 } | Select-Object -First 1
if (-not $c98) { throw 'chunk 98 (ScriptsPlayers) not found' }
$Script:IncludeReadDicts = ($c98.Ver -ge 2)
$pn = Read-PlayerNames -Bytes $bytes -Chunk $c98
'   chunk 98 version     : ' + $c98.Ver + '   readDicts=' + $pn.ReadDicts + '   numNames=' + $pn.Names.Count
'   names                : ' + ($pn.Names -join ', ')

# apply the swap
$newNames = New-Object System.Collections.Generic.List[string]
$outIdx = 0
foreach ($n in $pn.Names) {
  if ($swapOut -contains $n) {
    $replacement = $swapIn[$outIdx]
    '   swap                 : ' + $n + '  ->  ' + $replacement
    $newNames.Add($replacement)
    $outIdx++
  } else {
    $newNames.Add($n)
  }
}
if ($outIdx -ne $swapOut.Count) { throw "only $outIdx of $($swapOut.Count) dead names were found - state has changed, refusing" }
if ($newNames.Count -gt 16) { throw "name count $($newNames.Count) exceeds MAX_PLAYER_COUNT 16" }
'   new list             : ' + ($newNames -join ', ')

$payload = New-PlayerNamesPayload -ReadDicts $pn.ReadDicts -Names $newNames
'   new payload size     : ' + $payload.Length + ' (was ' + $c98.Size + ')'

if (-not $Apply) { ''; '   DRY RUN - pass -Apply to write'; 'RESULT: DRYRUN'; exit 0 }

# splice: everything before chunk 98's payload + new chunk header + payload + everything after
$out = New-Object System.IO.MemoryStream
$ow  = New-Object System.IO.BinaryWriter($out)
$ow.Write($bytes, 0, $c98.Header)
$ow.Write([uint32]98)
$ow.Write([uint16]$c98.Ver)
$ow.Write([int32]$payload.Length)
$ow.Write($payload, 0, $payload.Length)
$ow.Write($bytes, $c98.End, ($bytes.Length - $c98.End))
$ow.Flush()
$result = $out.ToArray()

# ------------------------------------------------------------------------------------------------
# VERIFY
# ------------------------------------------------------------------------------------------------
$fails = New-Object System.Collections.Generic.List[string]
$chk = Get-Chunks -Bytes $result
if ($chk.TocCount -ne $info.TocCount) { $fails.Add("TOC count changed") }
if ($chk.Chunks.Count -ne $info.Chunks.Count) { $fails.Add("chunk count changed $($info.Chunks.Count) -> $($chk.Chunks.Count)") }
$c98b = $chk.Chunks | Where-Object { $_.Id -eq 98 } | Select-Object -First 1
$pnb = Read-PlayerNames -Bytes $result -Chunk $c98b
if (($pnb.Names -join '|') -ne ($newNames -join '|')) { $fails.Add("chunk 98 names do not round-trip") }
# every other chunk must be byte-identical
foreach ($c in $info.Chunks) {
  if ($c.Id -eq 98) { continue }
  $cb = $chk.Chunks | Where-Object { $_.Id -eq $c.Id } | Select-Object -First 1
  if (-not $cb) { $fails.Add("chunk $($c.Id) disappeared"); continue }
  $a = $bytes[$c.Data..($c.End-1)]
  $b = $result[$cb.Data..($cb.End-1)]
  if ([System.BitConverter]::ToString($a) -ne [System.BitConverter]::ToString($b)) { $fails.Add("chunk $($c.Id) payload changed") }
}
if ($fails.Count -gt 0) {
  'VERIFY FAILED:'; $fails | ForEach-Object { '   ' + $_ }; 'RESULT: FAIL - nothing written'; exit 1
}
'   verify               : TOC intact, ' + ($chk.Chunks.Count-1) + ' other chunks byte-identical, chunk 98 round-trips'

if (Test-Path $OutScb) { Copy-Item $OutScb ($OutScb + '.bak-scriptplayers') -Force }
[System.IO.File]::WriteAllBytes($OutScb, $result)
'   wrote                : ' + $OutScb + '  (' + $result.Length + ' bytes, was ' + $bytes.Length + ')'
'RESULT: PASS - ScriptsPlayers now binds ' + ($swapIn -join ', ')
