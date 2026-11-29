# PatchMapSides.ps1 - append Ukraine skirmish players to a stock Generals ZH map. (A-25, Phase 2)
#
# WHY: the skirmish AI resolves its build list / script list by the SIDE string of the map's
# baked SidesList entries (Player.cpp:798-824, :869-901; AISkirmishPlayer.cpp:1078-1090).
# Stock maps bake one skirmish entry per stock faction (SkirmishAmerica, SkirmishGLA, ...).
# No Ukraine entry exists, so any AI slot set to a Ukraine faction demotes to a passive human
# (Player.cpp:817-824 forceHuman). This tool appends Ukraine entries in exactly the shape the
# stock entries use, plus the MANDATORY matching ScriptList entries in the map's
# PlayerScriptsList (mapped 1:1 by order into the unguarded
# Player::initFromDict -> ScriptList::duplicateAndQualify path - see CRASH-2026-11-27.md;
# a missing script list there is the crash that killed v2.2).
#
# Engine facts this implements (verified against TheSuperHackers/GeneralsGameCode source):
#  - File format: "CkMp" + Int32 count + {u8 len, name, u32 id}*  (TOC), then a flat stream of
#    top-level chunks: [u32 id][u16 version][i32 dataSize][data]. dataSize covers everything
#    after the size field (nested chunks included). (DataChunk.cpp)
#  - SidesList payload: Int32 sideCount, per side: Dict + Int32 buildListCount + build list
#    entries (v3 adds script/health/whiner/unsellable/repairable per entry), then Int32
#    teamCount + team Dicts, then a nested "PlayerScriptsList" chunk holding one "ScriptList"
#    subchunk per side, IN ORDER. (SidesList.cpp ParseSidesDataChunk/WriteSidesDataChunk)
#  - Dict pair: u32 (tocId << 8 | dataType); types BOOL=0 INT=1 REAL=2 ASCII=3 UNICODE=4;
#    ASCII: u16 len + bytes; UNICODE: u16 len + len*2 UTF-16LE bytes. (Dict.h/DataChunk.cpp)
#  - MAX_PLAYER_COUNT = 16: ParseSidesDataChunk breaks at side 16 - and the unread side bytes
#    then CORRUPT the teams parse. Never append past 16 total sides. (GameCommon.h)
#  - PlayerScriptsList subchunk count must also stay <= 16 (fixed-size ScriptList* array).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\PatchMapSides.ps1 -Dump -InMap <map>
#   powershell ... -Patch -InMap <map> -OutMap <out> [-Factions FactionUkraine,FactionUkraineZelenskyy,...]
#   powershell ... -Verify -InMap <map>
# Input may be compressed (as stored in MapsZH.big) or raw; output is always raw (uncompressed),
# which CachedFileInputStream accepts (CompressionManager::isDataCompressed check).
#
# Default factions (priority order; capped at MAX_PLAYER_COUNT=16 total):
#   FactionUkraine, FactionUkraineZelenskyy, FactionUkraineHrom, FactionUkraineMelnyk
param(
  [switch]$Dump,
  [switch]$Patch,
  [switch]$Verify,
  [Parameter(Mandatory=$true)][string]$InMap,
  [string]$OutMap,
  [string[]]$Factions,
  [string[]]$ReplaceFactions,   # entries "StockFaction=NewFaction": rewrite a baked side entry in place
  [string[]]$ReplaceSides       # entries "SideName=NewFaction": reclaim a spare CIVILIAN side by name
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'RefPack.ps1')

$MAX_PLAYERS = 16
# dict data types
$D_BOOL = 0; $D_INT = 1; $D_REAL = 2; $D_ASCII = 3; $D_UNICODE = 4

# ---------- byte helpers (PowerShell trap: [byte] -shl N wraps; always use BitConverter) ----------
function L32([byte[]]$b,[int]$i){ [BitConverter]::ToInt32($b,$i) }
function U16([byte[]]$b,[int]$i){ [BitConverter]::ToUInt16($b,$i) }
function U32([byte[]]$b,[int]$i){ [BitConverter]::ToUInt32($b,$i) }
function F32([byte[]]$b,[int]$i){ [BitConverter]::ToSingle($b,$i) }
function B32([int]$v){ [BitConverter]::GetBytes([int]$v) }
function B16([int]$v){ [BitConverter]::GetBytes([uint16]$v) }
function BA([string]$s){ ,([System.Text.Encoding]::ASCII.GetBytes($s)) }   # comma: preserve empty arrays
function BU([string]$s){ ,([System.Text.Encoding]::Unicode.GetBytes($s)) }

# ---------- TOC ----------
function Read-TOC([byte[]]$b) {
  if ($b.Length -lt 8 -or [System.Text.Encoding]::ASCII.GetString($b,0,4) -ne 'CkMp') { throw "not a CkMp map: $InMap" }
  $count = L32 $b 4
  $p = 8
  $names = @{}      # uint32 id -> name
  $ids   = @{}      # name -> uint32 id
  $order = New-Object System.Collections.ArrayList
  for ($k = 0; $k -lt $count; $k++) {
    $len = $b[$p]; $p++
    $name = [System.Text.Encoding]::ASCII.GetString($b, $p, $len); $p += $len
    $id = U32 $b $p; $p += 4
    $names[[uint32]$id] = $name
    $ids[$name] = [uint32]$id
    [void]$order.Add(@($name, [uint32]$id))
  }
  return @{ Names = $names; Ids = $ids; Order = $order; End = $p; Count = $count }
}

function Write-TOC($toc) {
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([byte[]]([byte]0x43,[byte]0x6B,[byte]0x4D,[byte]0x70)) # CkMp
  $bw.Write([int]$toc.Count)
  foreach ($e in $toc.Order) {
    $name = [System.Text.Encoding]::ASCII.GetBytes([string]$e[0]); $id = [uint32]$e[1]
    $bw.Write([byte]$name.Length)
    $bw.Write($name)
    $bw.Write($id)
  }
  $bw.Flush()
  return $ms.ToArray()
}

# ---------- top-level chunk walk ----------
function Read-TopChunks([byte[]]$b, [int]$start, $toc) {
  $chunks = New-Object System.Collections.ArrayList
  $p = $start
  while ($p -lt $b.Length) {
    if ($b.Length - $p -lt 10) { throw "trailing bytes at $p" }
    $id = U32 $b $p; $ver = U16 $b ($p+4); $size = L32 $b ($p+6)
    $name = $toc.Names[[uint32]$id]; if (-not $name) { $name = "?id=$id" }
    [void]$chunks.Add(@{ Name=$name; Id=[uint32]$id; Ver=$ver; Size=$size; Hdr=$p; Data=$p+10 })
    $p = $p + 10 + $size
  }
  return ,$chunks
}

# ---------- dict / sideslist parsing ----------
function Read-DictRaw([byte[]]$b, [int]$s, $toc, [ref]$pairsOut) {
  # returns end position; fills [ref] with list of @{Key=..;Type=..;Value=..}
  $pairs = New-Object System.Collections.ArrayList
  $n = U16 $b $s; $s += 2
  for ($j = 0; $j -lt $n; $j++) {
    $kt = L32 $b $s; $s += 4
    $kid = [uint32]($kt -shr 8); $type = $kt -band 0xFF
    $kname = $toc.Names[$kid]; if (-not $kname) { $kname = "?$kid" }
    switch ($type) {
      0 { $v = [bool]$b[$s]; $s += 1 }
      1 { $v = L32 $b $s; $s += 4 }
      2 { $v = F32 $b $s; $s += 4 }
      3 { $l = U16 $b $s; $s += 2; $v = [System.Text.Encoding]::ASCII.GetString($b,$s,$l); $s += $l }
      4 { $l = U16 $b $s; $s += 2; $v = [System.Text.Encoding]::Unicode.GetString($b,$s,$l*2); $s += $l*2 }
      default { throw "bad dict type $type" }
    }
    [void]$pairs.Add(@{ Key=$kname; Type=$type; Value=$v })
  }
  $pairsOut.Value = $pairs
  return $s
}

function New-DictBytes {
  # args: array of @{Type=..;Key=..(toc id uint32);Ascii=..;Unicode=..;Bool=..;Int=..}
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([uint16]$args.Count)
  foreach ($pair in $args) {
    $bw.Write([int](([uint32]$pair.Key) -shl 8 -bor ($pair.Type -band 0xFF)))
    switch ($pair.Type) {
      $D_BOOL   { $bw.Write([byte]([int][bool]$pair.Bool)) }
      $D_INT    { $bw.Write([int]$pair.Int) }
      $D_REAL   { $bw.Write([float]$pair.Real) }
      $D_ASCII  { $bw.Write([uint16]$pair.Ascii.Length); if ($pair.Ascii.Length -gt 0) { $bw.Write([System.Text.Encoding]::ASCII.GetBytes($pair.Ascii)) } }
      $D_UNICODE{ $bw.Write([uint16]$pair.Unicode.Length); if ($pair.Unicode.Length -gt 0) { $bw.Write([System.Text.Encoding]::Unicode.GetBytes($pair.Unicode)) } }
      default   { throw "bad type" }
    }
  }
  $bw.Flush()
  return $ms.ToArray()
}

# ---------- SidesList decode ----------
function Read-SidesList([byte[]]$b, [int]$dataPos, [int]$size, $toc, [int]$chunkVer) {
  $s = $dataPos
  $nSides = L32 $b $s; $sidesPos = $s + 4; $s = $sidesPos
  $sideList = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $nSides; $i++) {
    $dictStart = $s
    $pairs = $null
    $s = Read-DictRaw $b $s $toc ([ref]$pairs)
    $dictEnd = $s
    $blCount = L32 $b $s; $s += 4
    $blStart = $s
    for ($j = 0; $j -lt $blCount; $j++) {
      $l = U16 $b $s; $s += 2; $s += $l          # buildingName
      $l = U16 $b $s; $s += 2; $s += $l          # templateName
      $s += 16                                   # x,y,z,angle
      $s += 1                                    # initiallyBuilt
      $s += 4                                    # numRebuilds
      if ($chunkVer -ge 3) {
        $l = U16 $b $s; $s += 2; $s += $l        # script
        $s += 4                                  # health
        $s += 3                                  # whiner,unsellable,repairable
      }
    }
    [void]$sideList.Add(@{
      Index=$i; DictStart=$dictStart; DictEnd=$dictEnd; Dict=$pairs
      Name=($pairs | Where-Object Key -eq 'playerName' | ForEach-Object Value)
      Faction=($pairs | Where-Object Key -eq 'playerFaction' | ForEach-Object Value)
      BLCount=$blCount; BLStart=$blStart; BLEnd=$s
    })
  }
  $teamsCountPos = $s
  $nTeams = L32 $b $s; $teamsPos = $s + 4; $s = $teamsPos
  $teamList = New-Object System.Collections.ArrayList
  for ($i = 0; $i -lt $nTeams; $i++) {
    $pairs = $null
    $start = $s
    $s = Read-DictRaw $b $s $toc ([ref]$pairs)
    [void]$teamList.Add(@{ Start=$start; End=$s; Name=($pairs | Where-Object Key -eq 'teamName' | ForEach-Object Value); Owner=($pairs | Where-Object Key -eq 'teamOwner' | ForEach-Object Value) })
  }
  # nested PlayerScriptsList
  $pslHdr = $s
  $pslId = U32 $b $s; $pslVer = U16 $b ($s+4); $pslSize = L32 $b ($s+6)
  $pslName = $toc.Names[[uint32]$pslId]
  if ($pslName -ne 'PlayerScriptsList') { throw "expected nested PlayerScriptsList at $pslHdr, got $pslName" }
  $pslData = $s + 10
  $pslEnd = $pslData + $pslSize
  if ($pslEnd -ne ($dataPos + $size)) { throw ("PlayerScriptsList ends at {0} but chunk size says {1}" -f $pslEnd, ($dataPos+$size)) }
  # script list subchunks
  $q = $pslData; $scripts = New-Object System.Collections.ArrayList
  while ($q -lt $pslEnd) {
    $sid = U32 $b $q; $sver = U16 $b ($q+4); $ssz = L32 $b ($q+6)
    [void]$scripts.Add(@{ Id=[uint32]$sid; Ver=$sver; Size=$ssz; Hdr=$q })
    $q += 10 + $ssz
  }
  if ($q -ne $pslEnd) { throw "script subchunks overrun by $($q - $pslEnd)" }
  return @{
    NSides=$nSides; Sides=$sideList; SidesPos=$sidesPos
    NTeams=$nTeams; Teams=$teamList; TeamsCountPos=$teamsCountPos; TeamsPos=$teamsPos
    PslHdr=$pslHdr; PslVer=$pslVer; PslSize=$pslSize; PslData=$pslData; Scripts=$scripts
  }
}

# ---------- map IO ----------
function Get-MapBytes([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  if ([RefPack]::IsCompressed($b)) { return [RefPack]::Decompress($b) }
  return $b
}

# ---------- main flows ----------
$bytes = Get-MapBytes $InMap
$toc = Read-TOC $bytes
$chunks = Read-TopChunks $bytes $toc.End $toc
$sideChunk = $chunks | Where-Object Name -eq 'SidesList'
if (-not $sideChunk) { throw "no SidesList chunk in $InMap" }
$sl = Read-SidesList $bytes $sideChunk.Data $sideChunk.Size $toc $sideChunk.Ver

if ($Dump) {
  Write-Host ("map: $InMap  ({0} bytes, decompressed)" -f $bytes.Length)
  Write-Host ("top-level chunks: " + (($chunks | ForEach-Object { "$($_.Name)@v$($_.Ver),s$($_.Size)" }) -join ' '))
  Write-Host ("SidesList ver=$($sideChunk.Ver) sides=$($sl.NSides) teams=$($sl.NTeams) scriptlists=$($sl.Scripts.Count)")
  foreach ($sd in $sl.Sides) { Write-Host ("  [{0}] {1}  faction={2}  isHuman={3}  buildlist={4}" -f $sd.Index, $sd.Name, $sd.Faction, ($sd.Dict | Where-Object Key -eq 'playerIsHuman' | ForEach-Object Value), $sd.BLCount) }
  foreach ($t in $sl.Teams) { Write-Host ("  team {0} owner={1}" -f $t.Name, $t.Owner) }
  exit 0
}

if ($Patch) {
  if (-not $OutMap) { throw "-OutMap required with -Patch" }
  if (-not $Factions) { $Factions = @('FactionUkraine','FactionUkraineZelenskyy','FactionUkraineHrom','FactionUkraineMelnyk') }

  # player/faction naming per stock convention: SkirmishAmerica -> FactionAmerica
  function SideNameOf([string]$f) { if ($f.StartsWith('Faction')) { return 'Skirmish' + $f.Substring(7) } return 'Skirmish' + $f }

  # TOC ids needed; add missing ones at the END of the table (ids are indices, never shift existing)
  $neededNames = @('playerName','playerIsHuman','playerDisplayName','playerFaction','playerAllies','playerEnemies','teamName','teamOwner','teamIsSingleton','ScriptList')
  $newOrder = New-Object System.Collections.ArrayList
  foreach ($e in $toc.Order) { [void]$newOrder.Add($e) }
  $nextId = [uint32]((@($toc.Order | ForEach-Object { [uint32]$_[1] }) | Measure-Object -Maximum).Maximum + 1)
  $idMap = @{}
  foreach ($n in $neededNames) { $idMap[$n] = $toc.Ids[$n] }
  foreach ($n in $neededNames) {
    if (-not $idMap[$n]) {
      Write-Host "note: TOC lacks '$n' - appending new entry id=$nextId"
      [void]$newOrder.Add(@($n, $nextId))
      $idMap[$n] = $nextId
      $nextId++
    }
  }

  # already-patched guard + in-place replacements (Phase 2b: frees side slots under the
  # MAX_PLAYER_COUNT=16 cap without touching any stock behavior the lobby can reach)
  $replaceMap = @{}
  if ($ReplaceFactions) {
    # accept both array elements and a single comma-joined string (native arg quoting varies)
    $pairs = @($ReplaceFactions | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    foreach ($r in $pairs) {
      $parts = $r -split '=', 2
      if ($parts.Count -ne 2 -or -not $parts[0].Trim() -or -not $parts[1].Trim()) { throw "bad -ReplaceFactions entry '$r' (want StockFaction=NewFaction)" }
      $replaceMap[$parts[0].Trim()] = $parts[1].Trim()
    }
  }
  $sideReplace = @{}   # side index -> new dict byte[]
  $teamReplace = @{}   # team index -> new team byte[]

  # ---- Phase 2c: reclaim a SPARE CIVILIAN side by NAME ----
  # FactionCivilian is shared by PlyrCivilian and by per-map extras (Civ_Gat, Rain). Matching by
  # faction would be ambiguous (and would risk the civilian side prepareForMP keeps), so these are
  # addressed by the side's own name. Safety is enforced, not assumed: no build list, and every
  # team that side owns must be a singleton default team with no map object using it (verified by
  # the callers via OwnerCensus before invoking).
  $nameReplace = @{}
  if ($ReplaceSides) {
    $pairs = @($ReplaceSides | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    foreach ($r in $pairs) {
      $parts = $r -split '=', 2
      if ($parts.Count -ne 2 -or -not $parts[0].Trim() -or -not $parts[1].Trim()) { throw "bad -ReplaceSides entry '$r' (want SideName=NewFaction)" }
      $nameReplace[$parts[0].Trim()] = $parts[1].Trim()
    }
  }
  foreach ($sideName in @($nameReplace.Keys)) {
    $newF = $nameReplace[$sideName]
    $sd = $sl.Sides | Where-Object Name -eq $sideName
    if (-not $sd) { throw "replace-side: '$sideName' is not baked on this map" }
    if ($sl.Sides | Where-Object Faction -eq $newF) { throw "replace-side: faction '$newF' already present on this map" }
    if ($sideName -eq 'PlyrCivilian') { throw "replace-side: refusing to take PlyrCivilian (prepareForMP keeps FactionCivilian)" }
    if ($sd.BLCount -ne 0) { throw "replace-side: '$sideName' has a build list ($($sd.BLCount) entries) - refusing" }
    $newName = SideNameOf $newF
    $sideReplace[[int]$sd.Index] = [byte[]](New-DictBytes `
      (@{ Type=$D_ASCII;   Key=$idMap['playerName'];        Ascii=$newName }) `
      (@{ Type=$D_BOOL;    Key=$idMap['playerIsHuman'];     Bool=$false }) `
      (@{ Type=$D_UNICODE; Key=$idMap['playerDisplayName']; Unicode=$newName }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerFaction'];     Ascii=$newF }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerAllies'];      Ascii='' }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerEnemies'];     Ascii='' }))
    # Rename EVERY team this side owns, not just its default one. A side can own extra teams
    # (Mountain Guns' Civ_Gat owns 'GAT - Team'); leaving them pointing at a renamed side would
    # orphan them, which SidesList::validateSides silently reparents to neutral at load.
    # Renaming them all keeps the map's object ownership intact - and a census confirms these
    # extra teams own no map objects, so the rename is behaviour-preserving.
    $ti = 0
    foreach ($t in $sl.Teams) {
      if ($t.Owner -eq $sideName) {
        $newTeamName = if ($t.Name -eq ('team' + $sideName)) { 'team' + $newName } else { $t.Name + '_' + $newName }
        $teamReplace[$ti] = [byte[]](New-DictBytes `
          (@{ Type=$D_ASCII; Key=$idMap['teamName'];        Ascii=$newTeamName }) `
          (@{ Type=$D_ASCII; Key=$idMap['teamOwner'];       Ascii=$newName }) `
          (@{ Type=$D_BOOL;  Key=$idMap['teamIsSingleton']; Bool=$true }))
        Write-Host ("   team '{0}' -> '{1}' (owner {2})" -f $t.Name, $newTeamName, $newName)
      }
      $ti++
    }
    Write-Host ("reclaim: side[{0}] '{1}' -> {2} (faction {3}); team -> team{4}" -f $sd.Index, $sideName, $newName, $newF, $newName)
  }

  foreach ($stockF in @($replaceMap.Keys)) {
    $newF = $replaceMap[$stockF]
    $sd = $sl.Sides | Where-Object Faction -eq $stockF
    if (-not $sd) { throw "replace: stock faction '$stockF' not baked on this map" }
    if ($sl.Sides | Where-Object Faction -eq $newF) { throw "replace: new faction '$newF' already present on this map" }
    if ($sd.BLCount -ne 0) { throw "replace: side '$stockF' has a build list ($($sd.BLCount) entries) - refusing (would orphan pre-placed base)" }
    $newName = SideNameOf $newF
    $sideReplace[[int]$sd.Index] = [byte[]](New-DictBytes `
      (@{ Type=$D_ASCII;   Key=$idMap['playerName'];        Ascii=$newName }) `
      (@{ Type=$D_BOOL;    Key=$idMap['playerIsHuman'];     Bool=$false }) `
      (@{ Type=$D_UNICODE; Key=$idMap['playerDisplayName']; Unicode=$newName }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerFaction'];     Ascii=$newF }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerAllies'];      Ascii='' }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerEnemies'];     Ascii='' }))
    $ti = 0
    foreach ($t in $sl.Teams) {
      if ($t.Owner -eq $sd.Name) {
        if ($t.Name -eq ('team' + $sd.Name)) {
          $teamReplace[$ti] = [byte[]](New-DictBytes `
            (@{ Type=$D_ASCII; Key=$idMap['teamName'];        Ascii=('team' + $newName) }) `
            (@{ Type=$D_ASCII; Key=$idMap['teamOwner'];       Ascii=$newName }) `
            (@{ Type=$D_BOOL;  Key=$idMap['teamIsSingleton']; Bool=$true }))
        } else {
          throw ("replace: team '{0}' is owned by '{1}' and is not its default team - unsupported (add it to the census first)" -f $t.Name, $sd.Name)
        }
      }
      $ti++
    }
    Write-Host ("replace: side[{0}] {1} -> {2} (faction {3}); team -> team{4}" -f $sd.Index, $sd.Name, $newName, $newF, $newName)
  }
  # effective faction set after replacement (drives the append-skip check)
  $existing = @($sl.Sides | ForEach-Object { if ($replaceMap.ContainsKey($_.Faction)) { $replaceMap[$_.Faction] } else { $_.Faction } })
  $todo = @($Factions | Where-Object { $existing -notcontains $_ })
  if ($todo.Count -lt $Factions.Count) {
    Write-Host ("note: skipping already-present factions: " + (($Factions | Where-Object { $existing -contains $_ }) -join ', '))
  }

  # MAX_PLAYER_COUNT cap (see header comment: exceeding 16 corrupts the parse, not just drops)
  $headroom = $MAX_PLAYERS - $sl.NSides
  if ($todo.Count -gt $headroom) {
    Write-Host ("WARNING: map has {0} sides; only {1} slot(s) free of {2} - appending first {1} of: {3}" -f $sl.NSides, $headroom, $todo.Count, ($todo -join ','))
    $todo = @($todo | Select-Object -First $headroom)
  }

  # build appended side payloads: dict + empty build list (engine addPlayerByTemplate shape)
  $sideMs = New-Object System.IO.MemoryStream
  $sideW = New-Object System.IO.BinaryWriter($sideMs)
  $teamMs = New-Object System.IO.MemoryStream
  $teamW = New-Object System.IO.BinaryWriter($teamMs)
  $appended = @()
  foreach ($f in $todo) {
    $pname = SideNameOf $f
    $d = [byte[]](New-DictBytes `
      (@{ Type=$D_ASCII;   Key=$idMap['playerName'];        Ascii=$pname }) `
      (@{ Type=$D_BOOL;    Key=$idMap['playerIsHuman'];     Bool=$false }) `
      (@{ Type=$D_UNICODE; Key=$idMap['playerDisplayName']; Unicode=$pname }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerFaction'];     Ascii=$f }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerAllies'];      Ascii='' }) `
      (@{ Type=$D_ASCII;   Key=$idMap['playerEnemies'];     Ascii='' }))
    $sideW.Write($d, 0, $d.Length)
    $sideW.Write([int]0)                                            # buildListCount = 0
    $td = [byte[]](New-DictBytes `
      (@{ Type=$D_ASCII; Key=$idMap['teamName'];        Ascii=('team' + $pname) }) `
      (@{ Type=$D_ASCII; Key=$idMap['teamOwner'];       Ascii=$pname }) `
      (@{ Type=$D_BOOL;  Key=$idMap['teamIsSingleton']; Bool=$true }))
    $teamW.Write($td, 0, $td.Length)
    $appended += @{ Faction=$f; Player=$pname }
  }
  $sideW.Flush(); $teamW.Flush()
  $newSideBytes = $sideMs.ToArray()
  $newTeamBytes = $teamMs.ToArray()

  # empty ScriptList chunk per appended side (mandatory; see header comment)
  $scriptChunkId = $idMap['ScriptList']
  $scriptVer = 1
  if ($sl.Scripts.Count -gt 0) { $scriptVer = $sl.Scripts[0].Ver }
  $scriptMs = New-Object System.IO.MemoryStream
  $scriptW = New-Object System.IO.BinaryWriter($scriptMs)
  for ($i = 0; $i -lt $appended.Count; $i++) {
    $scriptW.Write([uint32]$scriptChunkId)
    $scriptW.Write([uint16]$scriptVer)
    $scriptW.Write([int]0)
  }
  $scriptW.Flush()
  $newScriptBytes = $scriptMs.ToArray()

  # re-serialize the SidesList payload (stock entries verbatim except replaced dicts/teams)
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([int]($sl.NSides + $appended.Count))                                  # side count
  foreach ($sd in $sl.Sides) {
    if ($sideReplace.ContainsKey([int]$sd.Index)) {
      $d = $sideReplace[[int]$sd.Index]; $bw.Write($d, 0, $d.Length)              # replaced dict
    } else {
      $bw.Write($bytes, $sd.DictStart, ($sd.DictEnd - $sd.DictStart))             # original dict verbatim
    }
    # build-list block = count int + entries; DictEnd is the count's position
    $bw.Write($bytes, $sd.DictEnd, ($sd.BLEnd - $sd.DictEnd))
  }
  $bw.Write($newSideBytes)                                                        # + appended sides
  $bw.Write([int]($sl.NTeams + $appended.Count))                                  # team count
  $ti = 0
  foreach ($t in $sl.Teams) {
    if ($teamReplace.ContainsKey($ti)) {
      $td = $teamReplace[$ti]; $bw.Write($td, 0, $td.Length)                      # replaced team
    } else {
      $bw.Write($bytes, $t.Start, ($t.End - $t.Start))                            # original team verbatim
    }
    $ti++
  }
  $bw.Write($newTeamBytes)                                                        # + appended teams
  # nested PlayerScriptsList: original verbatim + appended empty ScriptLists
  $pslPayloadLen = $sl.PslSize + $newScriptBytes.Length
  $ow2 = $bw
  $ow2.Write($bytes, $sl.PslHdr, 6)   # id (4) + version (2) verbatim
  $ow2.Write([int]$pslPayloadLen)     # new size
  $ow2.Write($bytes, $sl.PslData, $sl.PslSize)
  $ow2.Write($newScriptBytes)
  $bw.Flush()
  $newPayload = $ms.ToArray()

  # splice file: TOC (possibly grown) + chunks with SidesList replaced
  $out = New-Object System.IO.MemoryStream
  $ow = New-Object System.IO.BinaryWriter($out)
  $tocBytes = [byte[]](Write-TOC @{ Count=$newOrder.Count; Order=$newOrder })
  $ow.Write($tocBytes, 0, $tocBytes.Length)
  # chunks before SidesList
  foreach ($c in $chunks) {
    if ($c.Hdr -lt $sideChunk.Hdr) { $ow.Write($bytes, $c.Hdr, 10 + $c.Size) }
  }
  # SidesList header (id+ver verbatim, new size) + payload
  $ow.Write($bytes, $sideChunk.Hdr, 6)   # id (4) + version (2)
  $ow.Write([int]$newPayload.Length)
  $ow.Write($newPayload, 0, $newPayload.Length)
  # chunks after SidesList
  foreach ($c in $chunks) {
    if ($c.Hdr -gt $sideChunk.Hdr) { $ow.Write($bytes, $c.Hdr, 10 + $c.Size) }
  }
  $ow.Flush()
  $outBytes = $out.ToArray()

  $dir = Split-Path $OutMap -Parent
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllBytes($OutMap, $outBytes)
  Write-Host ("patched: {0}  ({1} -> {2} bytes; sides {3} -> {4}; scriptlists {5} -> {6})" -f $OutMap, $bytes.Length, $outBytes.Length, $sl.NSides, ($sl.NSides + $appended.Count), $sl.Scripts.Count, ($sl.Scripts.Count + $appended.Count))
  foreach ($a in $appended) { Write-Host ("  + {0}  faction={1}  team=team{0}  scriptlist=empty" -f $a.Player, $a.Faction) }
  if ($appended.Count -lt $Factions.Count) {
    Write-Host ("  NOT APPENDED (no side slots left or already present): " + (($Factions | Where-Object { $appended.Faction -notcontains $_ }) -join ', '))
  }
  exit 0
}

if ($Verify) {
  $fail = 0
  function Check([bool]$ok, [string]$msg) { if ($ok) { Write-Host "  OK  $msg" } else { Write-Host "  FAIL $msg"; $script:fail++ } }
  Write-Host ("verify: $InMap")
  Check ($bytes.Length -gt 0) "map loads"
  # contiguous top-level chunk walk
  $p = $toc.End; $walkOK = $true
  while ($p -lt $bytes.Length) { if ($bytes.Length - $p -lt 10) { $walkOK = $false; break }; $p += 10 + (L32 $bytes ($p+6)) }
  Check ($walkOK -and $p -eq $bytes.Length) "top-level chunks parse contiguously to EOF"
  Check ($sl.NSides -le $MAX_PLAYERS) ("side count {0} <= {1} (exceeding corrupts the teams parse)" -f $sl.NSides, $MAX_PLAYERS)
  Check ($sl.Scripts.Count -eq $sl.NSides) ("scriptlists ({0}) == sides ({1}) - 1:1 by order" -f $sl.Scripts.Count, $sl.NSides)
  # every side has a default team
  $teamNames = @($sl.Teams | ForEach-Object Name)
  $missing = @($sl.Sides | Where-Object { $teamNames -notcontains ('team' + $_.Name) })
  Check ($missing.Count -eq 0) ("every side has team<name> default team (missing: $($missing.Count))")
  # appended Ukraine sides
  $uk = @($sl.Sides | Where-Object { $_.Faction -like 'FactionUkraine*' })
  foreach ($u in $uk) {
    $idx = $u.Index
    $name = $u.Name
    Check ($name -eq ('Skirmish' + $u.Faction.Substring(7))) "side[$idx] name $name matches faction $($u.Faction)"
    Check ($teamNames -contains ('team' + $name)) "team$($name) present"
    Check ($idx -lt $sl.Scripts.Count) "side[$idx] has a ScriptList entry"
    if ($idx -lt $sl.Scripts.Count) { Check ($sl.Scripts[$idx].Size -eq 0) "side[$idx] scriptlist is a valid empty ScriptList chunk" }
  }
  if ($uk.Count -eq 0) { Write-Host "  NOTE no Ukraine sides present (unpatched?)" }
  # no orphaned team owners (a team owned by a name that is no longer a side would be
  # silently reparented to neutral by SidesList::validateSides at load)
  $sideNames = @($sl.Sides | ForEach-Object Name)
  $orphan = @($sl.Teams | Where-Object { $sideNames -notcontains $_.Owner })
  Check ($orphan.Count -eq 0) ("every team owner is an existing side (orphans: $($orphan.Count) - $($orphan | ForEach-Object { $_.Name + '->' + $_.Owner }))")
  Write-Host ("RESULT: " + $(if ($fail -eq 0) { 'PASS' } else { "FAIL ($fail)" }))
  exit $(if ($fail -eq 0) { 0 } else { 1 })
}

throw "specify -Dump, -Patch or -Verify"
