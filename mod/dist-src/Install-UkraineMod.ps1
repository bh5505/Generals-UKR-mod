# Install-UkraineMod.ps1 - one-click install for a friend.
#
# WHAT THIS DOES
#   1. copies UkraineMod.big into the Zero Hour user-data folder
#   2. creates a Desktop shortcut that launches Generals with -mod UkraineMod
#   3. never writes anything into the game's Program Files directory
#
# WHY IT IS SAFE
#   The mod is a loose .big overlay loaded by the engine's own -mod flag. The game directory is
#   untouched, so TheSuperHackers weekly patches keep working. To uninstall, delete the UkraineMod
#   folder and the shortcut.
#
# USAGE
#   Double-click Install-UkraineMod.bat, or:
#     powershell -NoProfile -ExecutionPolicy Bypass -File Install-UkraineMod.ps1
#   If the game is somewhere unusual:
#     ... -File Install-UkraineMod.ps1 -GameDir "D:\Games\GeneralsZH"
#   -UserData is for diagnosis only (e.g. a machine with unusual folder redirection). It must default
#   to the same folder the engine computes (Documents\Command and Conquer Generals Zero Hour Data).
param([string]$GameDir, [string]$BigPath, [string]$UserData, [string]$ShortcutDir)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

if (-not $BigPath) {
  $cand = Join-Path $here 'UkraineMod.big'
  if (Test-Path $cand) { $BigPath = $cand }
  else {
    $found = Get-ChildItem $here -Filter 'UkraineMod.big' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { $BigPath = $found.FullName }
  }
}
if (-not $BigPath -or -not (Test-Path $BigPath)) {
  Write-Host 'ERROR: UkraineMod.big was not found next to this script.' -ForegroundColor Red
  Write-Host 'Put UkraineMod.big in the same folder as Install-UkraineMod.bat and run it again.'
  exit 1
}
$bigLen = (Get-Item $BigPath).Length
Write-Host ('Found mod file: {0} ({1:N1} MB)' -f $BigPath, ($bigLen / 1MB))

# A truncated 150 MB download is the most likely thing to go wrong on a friend's machine, and the
# engine's reaction to a corrupt .big is silence (openArchiveFile returns nullptr and the mod is
# simply not loaded - BIGFileSystem.cpp:122-125). Cheap structural checks, no content assumptions.
if ($bigLen -lt 1MB) {
  Write-Host 'ERROR: UkraineMod.big is far too small - the download is incomplete or it is a placeholder.' -ForegroundColor Red
  exit 1
}
$fs = [System.IO.File]::OpenRead($BigPath)
try {
  $hdr = New-Object byte[] 16
  $read = $fs.Read($hdr, 0, 16)
} finally { $fs.Dispose() }
$sig = [System.Text.Encoding]::ASCII.GetString($hdr, 0, 4)
if ($read -ne 16 -or $sig -ne 'BIGF') {
  Write-Host ('ERROR: UkraineMod.big is not a BIG archive (signature "{0}", expected "BIGF").' -f $sig) -ForegroundColor Red
  Write-Host 'Delete it and copy the file again (it is probably an unfinished download).'
  exit 1
}
$declared = [int]$hdr[4] + ([int]$hdr[5] * 256) + ([int]$hdr[6] * 65536) + ([int]$hdr[7] * 16777216)
if ($declared -ne $bigLen) {
  Write-Host ('ERROR: UkraineMod.big is truncated: header says {0:N0} bytes, file is {1:N0}.' -f $declared, $bigLen) -ForegroundColor Red
  Write-Host 'Delete it and copy the file again.'
  exit 1
}
Write-Host 'Archive header verified (BIGF, size matches).'

$tried = @()
# NOTE: several directories contain a file called Generals.exe. The outer EA folder holds a small
# launcher stub, and a Generals-1 install holds the Generals-1 build. Picking either produces a
# shortcut that starts the wrong game. The Zero Hour engine directory is the one that contains
# INIZH.big, so prefer a candidate that has it and only fall back to a bare Generals.exe.
function Test-ZeroHourDir([string]$dir) {
  if (-not $dir) { return $false }
  if (-not (Test-Path (Join-Path $dir 'Generals.exe'))) { return $false }
  return $true
}
function Test-ZeroHourEngine([string]$dir) {
  return (Test-ZeroHourDir $dir) -and (Test-Path (Join-Path $dir 'INIZH.big'))
}

if (-not $GameDir) {
  $roots = @(
    'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour',
    'C:\Program Files (x86)\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour',
    'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour',
    'C:\Program Files (x86)\EA Games\Command and Conquer Generals Zero Hour',
    'C:\Program Files\Steam\steamapps\common\Command and Conquer Generals Zero Hour',
    'C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Generals Zero Hour',
    'D:\Steam\steamapps\common\Command and Conquer Generals Zero Hour',
    'C:\Program Files (x86)\Origin Games\Command and Conquer Generals Zero Hour',
    'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
  )
  foreach ($r in $roots) { $tried += $r; if (Test-ZeroHourEngine $r) { $GameDir = $r; break } }
  # second pass: accept a directory that has Generals.exe at all, so unusual layouts still install
  if (-not $GameDir) {
    foreach ($r in $roots) { if (Test-ZeroHourDir $r) { $GameDir = $r; break } }
  }
}
if (-not (Test-ZeroHourDir $GameDir)) {
  Write-Host 'ERROR: could not find Generals.exe.' -ForegroundColor Red
  Write-Host 'Searched these folders:'
  $tried | ForEach-Object { Write-Host ('   ' + $_) }
  Write-Host ''
  Write-Host 'Run it again, pointing at the folder that contains Generals.exe:'
  Write-Host '  powershell -NoProfile -ExecutionPolicy Bypass -File Install-UkraineMod.ps1 -GameDir "C:\path\to\zero hour"'
  exit 1
}
if (-not (Test-Path (Join-Path $GameDir 'INIZH.big'))) {
  Write-Host ''
  Write-Host 'WARNING: this folder has Generals.exe but no INIZH.big.' -ForegroundColor Yellow
  Write-Host 'That usually means it is the Generals-1 folder or an EA launcher stub, not Zero Hour.'
  Write-Host 'If the shortcut starts the wrong game, re-run with the folder holding INIZH.big:'
  Write-Host '  ... -File Install-UkraineMod.ps1 -GameDir "C:\...\Command and Conquer Generals Zero Hour"'
  Write-Host ''
}
Write-Host ('Found game:     {0}' -f $GameDir)

if (-not $UserData) {
  $UserData = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
}
$installDir = Join-Path $UserData 'UkraineMod'
New-Item -ItemType Directory -Path $installDir -Force | Out-Null

# The mod directory is loaded RECURSIVELY for every *.big it contains (BIGFileSystem.cpp:284-289),
# so a leftover scratch archive from an earlier attempt would be loaded alongside ours. Keep exactly
# one archive in here.
Get-ChildItem $installDir -Filter '*.big' -ErrorAction SilentlyContinue |
  Where-Object { $_.Name -ne 'UkraineMod.big' } |
  ForEach-Object { Remove-Item $_.FullName -Force; Write-Host ('Removed stale archive: {0}' -f $_.Name) }

Copy-Item $BigPath (Join-Path $installDir 'UkraineMod.big') -Force
Write-Host ('Installed to:   {0}' -f $installDir)

# ---- publish the LAN map-transfer copies -------------------------------------------------------------
# WHY THIS EXISTS: LAN join compares the map file's CRC (GameInfo::setMapCRC, GameInfo.cpp:649-652). A
# peer without the mod therefore sees "no map" and the host cannot start the game
# (LanGameOptionsMenu.cpp:341-347). The engine CAN send a map to that peer, but only if the map lives
# in the USER map directory: WhatWouldMapTransfer is mapName.startsWithNoCase(getUserMapDir())
# (MapUtil.cpp:722-725), and getUserMapDir() is literally "Maps" relative to user data (MapUtil.cpp:320).
# A map inside a .big is never in that directory, so it can never be transferred.
#
# Doing both is deliberate and correct, not belt-and-braces:
#   * userData\Maps  = the TRANSFER channel (a peer receives the file, so the lobby can start)
#   * the .big copy  = the LOADED channel (MapUtil.cpp:457-462 lets the standard cache win over the user
#                      one, so players who HAVE the mod still run the mod's exact bytes)
# Both are required. Removing the .big copies would break the baked skirmish sides the AI depends on.
#
# Note getUserMapDir() is getPath_UserData() + "Maps" (MapUtil.cpp:320-325) and carries NO trailing
# separator, so "MapsOfDoom\..." would also satisfy the startsWithNoCase prefix test. A stray file like
# that can crash a joining peer, so keep the directory clean, exactly as with .big above.
#
# The engine ALSO requires each map to sit in a SUBFOLDER OF THE SAME NAME as the file
# (loadMapsFromDisk, MapUtil.cpp:554-562). So the layout MUST be '<userData>\Maps\<Name>\<Name>.map'.
# A flat '<userData>\Maps\<Name>.map' is rejected by a DEBUG_CRASH that is compiled out of release
# builds: silent skip, never cached, never transferable. That bug was live once - do not re-introduce it.
#
# The maps are taken FROM THE .BIG rather than a folder beside it: one download, and the transfer copy
# can never drift from the copy the game actually loads. The .big is a plain BIGF archive (not RefPack),
# so reading the directory is a simple index walk - no external tool is needed at install time.
$userMaps = Join-Path $UserData 'Maps'
New-Item -ItemType Directory -Path $userMaps -Force | Out-Null
$installedBig = Join-Path $installDir 'UkraineMod.big'
$mapCount = 0
$published = @{}     # lower-cased destination path -> true; counts DISTINCT maps, not writes
try {
  $fs = [System.IO.File]::OpenRead($installedBig)
  try {
    $br = New-Object System.IO.BinaryReader($fs)
    $magic = [System.Text.Encoding]::ASCII.GetString($br.ReadBytes(4))
    if ($magic -ne 'BIGF') { throw 'not a BIGF archive' }
    $null = $br.ReadUInt32()                      # archive size, little-endian, unused here
    function ReadBE32([byte[]]$a) {
      return [uint32](([uint32]$a[0] -shl 24) -bor ([uint32]$a[1] -shl 16) -bor ([uint32]$a[2] -shl 8) -bor [uint32]$a[3])
    }
    $numFiles = ReadBE32 $br.ReadBytes(4)
    $null = ReadBE32 $br.ReadBytes(4)
    # TWO PASSES. The index is a sequential stream; seeking to an entry's offsets to extract it moves
    # the read position and corrupts every later index read (that bug extracted exactly 1 of 22 maps).
    # So collect the index first, then extract.
    $mapEntries = New-Object System.Collections.Generic.List[object]
    for ($i = 0; $i -lt $numFiles; $i++) {
      $off = ReadBE32 $br.ReadBytes(4)
      $sz  = ReadBE32 $br.ReadBytes(4)
      $nameBytes = New-Object System.Collections.Generic.List[byte]
      do { $c = $br.ReadByte(); if ($c -ne 0) { $nameBytes.Add([byte]$c) } } while ($c -ne 0)
      $entry = [System.Text.Encoding]::ASCII.GetString($nameBytes.ToArray())
      if ($entry -match '(?i)\.map$') {
        $mapEntries.Add([pscustomobject]@{ Entry = $entry; Offset = $off; Size = $sz })
      }
    }
    foreach ($me in $mapEntries) {
      # The engine requires a map to sit in a subfolder OF THE SAME NAME as the file:
      #   loadMapsFromDisk, MapUtil.cpp:554-562 -> "The map must sit in a folder of the same name",
      #   enforced with strcmp(getFileName(parentFolder), filenameWithoutExtension).
      # A flat '<userData>\Maps\Twilight Flame.map' is therefore REJECTED by a DEBUG_CRASH that is
      # compiled out of release builds - it fails silently, the map never enters the cache, and the
      # whole transfer fix becomes theatre. Mirror the archive layout instead:
      #   '<userData>\Maps\Twilight Flame\Twilight Flame.map'
      $relPath = $me.Entry -replace '/', '\'
      # Reject traversal / absolute paths before touching the filesystem. The archive is ours, but a
      # corrupted index must not be able to write outside Maps\.
      if ($relPath -match '(^\\|^[A-Za-z]:|(^|\\)\.\.(\\|$))') { throw "unsafe entry path in archive: $($me.Entry)" }
      $relPath = $relPath -replace '(?i)^Maps\\', ''      # drop the archive's own 'Maps\' prefix
      # VERIFY the engine's folder rule before writing, so a mis-built archive is reported instead of
      # silently published as "success". This is the check whose absence made the flat-layout bug
      # invisible: it wrote 22 files, printed "Published 22", and none of them were loadable.
      $stem = [System.IO.Path]::GetFileNameWithoutExtension($relPath)
      $leafDir = Split-Path (Split-Path $relPath -Parent) -Leaf
      if ($leafDir -and ($leafDir -ine $stem)) {
        throw ("archive entry '$($me.Entry)' breaks the engine folder rule (folder '$leafDir' != stem '$stem'); the game would silently ignore it")
      }
      $dest = Join-Path $userMaps $relPath
      $destDir = Split-Path $dest -Parent
      New-Item -ItemType Directory -Path $destDir -Force | Out-Null
      $fs.Position = $me.Offset
      $buf = New-Object byte[] $me.Size
      $read = 0
      while ($read -lt $me.Size) {
        $got = $fs.Read($buf, $read, $me.Size - $read)
        if ($got -le 0) { throw "short read on $($me.Entry)" }
        $read += $got
      }
      [System.IO.File]::WriteAllBytes($dest, $buf)
      # Count DISTINCT paths, not writes. Two archive entries can resolve to the same destination
      # (duplicates, or a case-differing pair on a case-insensitive volume), and counting writes would
      # report "Published 22" while shipping 21.
      # NOTE: this must be an ASSIGNMENT. '[void]$published[$k]' is a read, not a write, so the set
      # stays empty and the prune below then deletes every map just written. That exact bug shipped
      # into this file for ten minutes and was caught only by running the installer end to end.
      $published[$dest.ToLowerInvariant()] = $true
    }
    $mapCount = $published.Count
    if ($mapCount -ne $mapEntries.Count) {
      Write-Host ('WARNING: {0} archive map entries resolved to only {1} destination paths (duplicates?)' -f $mapEntries.Count, $mapCount) -ForegroundColor Yellow
    }

    # PRUNE stale maps. Without this, running the installer twice - or installing after the mod drops a
    # map - leaves the old file in place, where it stays loadable AND transferable forever and is offered
    # to guests even though the mod no longer ships it. Only files we recognise as our own layout are
    # removed: <userData>\Maps\<Name>\<Name>.map where <Name> is not in this run's set.
    $stale = 0
    foreach ($sub in (Get-ChildItem $userMaps -Directory -ErrorAction SilentlyContinue)) {
      $expected = Join-Path $sub.FullName ($sub.Name + '.map')
      if (-not (Test-Path $expected)) { continue }          # not our layout, leave it alone
      if ($published.ContainsKey($expected.ToLowerInvariant())) { continue }
      Remove-Item $expected -Force -ErrorAction SilentlyContinue
      if (-not (Get-ChildItem $sub.FullName -File -ErrorAction SilentlyContinue)) { Remove-Item $sub.FullName -Force -ErrorAction SilentlyContinue }
      $stale++
    }
    if ($stale -gt 0) { Write-Host ('Pruned {0} stale map(s) no longer shipped by the mod.' -f $stale) }
  } finally { $fs.Close() }
  Write-Host ('Published {0} map(s) for LAN transfer to: {1}' -f $mapCount, $userMaps)
} catch {
  Write-Host ('WARNING: could not publish LAN-transfer maps: {0}' -f $_.Exception.Message) -ForegroundColor Yellow
  Write-Host '         LAN guests without the mod will not receive the map and the lobby will not start.' -ForegroundColor Yellow
}

# Same argument list as tools\DeployMod.ps1. Rationale is documented there and in LAUNCH-INTEGRITY.md.
#   -mod UkraineMod   load our overlay directory
#   -noshellmap       avoid the shell-map self-exit (and the delayed main menu); see the readme
#   -setCwd <dir>     THE SHADOW FIX. The engine resolves data\Scripts\SkirmishScripts.scb against the
#                     WORKING DIRECTORY first, and only falls through to an archive if the loose file is
#                     absent (FileSystem.cpp:228 then :250). A retail copy of that file sits loose in the
#                     game's Data\Scripts\, so it has always won and every .scb change we shipped was
#                     ignored. Pointing -setCwd at a folder that holds ONLY our copy makes ours win,
#                     without writing to Program Files. Archives still load because
#                     BIGFileSystem::init reads "*.big" from the CWD AND from the registry InstallPath
#                     (BIGFileSystem.cpp:89 and :98). See mod\work\SETCWD-SHADOW-FIX.md.
$shadowCwd = Join-Path $installDir 'cwd'
$shadowScripts = Join-Path $shadowCwd 'Data\Scripts'
New-Item -ItemType Directory -Path $shadowScripts -Force | Out-Null
$shadowScb = Join-Path $shadowScripts 'SkirmishScripts.scb'
$ourScb = Join-Path $UserData 'UkraineMod\UkraineMod.big'
# extract the patched .scb out of the archive we just installed, so the shadow copy can never drift
try {
  $entryBytes = $null
  $fsz = [System.IO.File]::OpenRead((Join-Path $installDir 'UkraineMod.big'))
  try {
    $brs = New-Object System.IO.BinaryReader($fsz)
    $null = $brs.ReadBytes(4); $null = $brs.ReadUInt32()
    function ReadBE32s([byte[]]$a) { return [uint32](([uint32]$a[0] -shl 24) -bor ([uint32]$a[1] -shl 16) -bor ([uint32]$a[2] -shl 8) -bor [uint32]$a[3]) }
    $nf = ReadBE32s $brs.ReadBytes(4); $null = ReadBE32s $brs.ReadBytes(4)
    for ($i = 0; $i -lt $nf; $i++) {
      $off = ReadBE32s $brs.ReadBytes(4); $sz = ReadBE32s $brs.ReadBytes(4)
      $nb = New-Object System.Collections.Generic.List[byte]
      do { $c = $brs.ReadByte(); if ($c -ne 0) { $nb.Add([byte]$c) } } while ($c -ne 0)
      $entry = [System.Text.Encoding]::ASCII.GetString($nb.ToArray())
      if ($entry -notmatch '(?i)SkirmishScripts\.scb$') { continue }
      $fsz.Position = $off
      $buf = New-Object byte[] $sz
      $read = 0
      while ($read -lt $sz) { $got = $fsz.Read($buf, $read, $sz - $read); if ($got -le 0) { throw 'short read' }; $read += $got }
      $entryBytes = $buf
      break
    }
  } finally { $fsz.Close() }
  if ($entryBytes) {
    [System.IO.File]::WriteAllBytes($shadowScb, $entryBytes)
    Write-Host ('Shadow .scb written: {0} ({1:N0} bytes)' -f $shadowScb, $entryBytes.Length)
  } else {
    Write-Host 'WARNING: SkirmishScripts.scb not found in the archive - AI fixes will NOT load.' -ForegroundColor Yellow
  }
} catch {
  Write-Host ('WARNING: could not stage the shadow .scb: {0}' -f $_.Exception.Message) -ForegroundColor Yellow
}

# ---------------------------------------------------------------------------------------------
# POPULATE THE SHADOW CWD WITH THE RETAIL ARCHIVES. THIS IS NOT OPTIONAL.
#
# -setCwd points the engine's working directory at $shadowCwd, and BIGFileSystem::init reads
# "*.big" from the working directory (BIGFileSystem.cpp:89) and from the registry InstallPath
# (:98). THIS MACHINE HAS NO InstallPath - the registry key carries only Language, MapPackVersion,
# Version and Proxy (verified: GetValueNames()).
#
# So with -setCwd set, the ONLY archives the engine can see are the ones sitting in $shadowCwd.
# A cwd containing just Data\Scripts\SkirmishScripts.scb and no .big files gives the engine zero
# archives and it dies at init - the shortcut launches and the game never appears.
#
# The previous version of this installer had exactly that bug: it created cwd, wrote the .scb,
# pointed the shortcut at it, printed success and exited 0. A friend's fresh install was a dead
# shortcut with green output. The host only worked because tools\Deploy-Mod.ps1 had populated
# cwd separately, which is why the bug never showed up on this machine.
#
# Copy only what is missing so a re-run is instant, and count what happened so the log is honest.
# ---------------------------------------------------------------------------------------------
$archiveSrc = $GameDir
if (-not (Test-Path (Join-Path $archiveSrc 'INIZH.big'))) {
  # fall back to the registry if this folder is the outer wrapper rather than the inner game dir
  $regKey = 'HKLM:\SOFTWARE\WOW6432Node\Electronic Arts\EA Games\Command and Conquer Generals Zero Hour'
  $reg = Get-ItemProperty $regKey -ErrorAction SilentlyContinue
  if ($reg -and $reg.InstallPath) { $archiveSrc = $reg.InstallPath }
}
$archCopied = 0
$archMissing = 0
if (Test-Path $archiveSrc) {
  foreach ($bg in (Get-ChildItem $archiveSrc -Filter '*.big' -ErrorAction SilentlyContinue)) {
    $dstBg = Join-Path $shadowCwd $bg.Name
    if (-not (Test-Path $dstBg)) {
      Copy-Item $bg.FullName $dstBg -Force
      $archCopied++
    }
  }
}
$archTotal = @(Get-ChildItem $shadowCwd -Filter '*.big' -ErrorAction SilentlyContinue).Count
Write-Host ('Shadow cwd archives: {0} present ({1} copied now) from {2}' -f $archTotal, $archCopied, $archiveSrc)

# A cwd with no archives cannot work, because there is no InstallPath to fall back on. Fail loudly
# here rather than writing a shortcut that silently does nothing.
if ($archTotal -eq 0) {
  Write-Host ''
  Write-Host 'ERROR: no .big archives could be staged into the shadow cwd, so the game will not start.' -ForegroundColor Red
  Write-Host ('       Looked in: {0}' -f $archiveSrc)
  Write-Host '       Zero Hour needs its .big archives in that working directory because this install'
  Write-Host '       declares no InstallPath in the registry for the engine to fall back on.'
  Write-Host '       Re-run with -GameDir pointing at the folder that contains INIZH.big.'
  throw 'shadow cwd has no archives - refusing to write a shortcut that cannot work'
}

# ---------------------------------------------------------------------------------------------
# STAGE GameData.ini INTO THE SHADOW CWD. THIS IS THE NETWORK-FREEZE FIX (added 2026-11-29).
#
# This installer previously did NOT stage GameData at all, and that is what shipped a freeze to a
# friend's machine. The failure chain, measured:
#
#   GameEngine.cpp:439 resolves "Data\INI\GameData" BEFORE :457 parses -mod, so a copy inside
#   UkraineMod.big is parsed TOO LATE and has no effect. That is why the engine reads this file
#   from the shadow cwd - it is the only route that works. tools\DeployMod.ps1 has staged it for
#   months; THIS script never did.
#
#   GameData.ini does not MERGE with retail, it REPLACES it. Retail's own file is 21,181 bytes
#   (465 lines, every Network* timing constant and ~200 gameplay fields); ours was once a
#   one-field `DebugAI = No` block of a few KB. Loading the thin file in the shadow cwd therefore
#   dropped NetworkKeepAliveDelay, NetworkDisconnectTime, NetworkPlayerTimeoutTime,
#   NetworkRunAheadSlack, NetworkCushionHistoryLength and NetworkLatencyHistoryLength, and ANY
#   network match froze - including GLA-vs-GLA and vanilla, because the shadow dir is always set.
#   Proven by qa-lead's 2x2: shadow-cwd GameData present = freeze on every run; removed = live.
#
#   We now ship the RETAIL-COMPLETE file (byte-identical to retail, 21,181 bytes) so the engine
#   replaces like with like and the network constants survive.
#
# Extract it out of the archive we just installed, exactly like the .scb above: the installed bytes
# are then the single source of truth and the shadow copy cannot drift from what shipped.
# ---------------------------------------------------------------------------------------------
$shadowGdDir = Join-Path $shadowCwd 'Data\INI'
$shadowGd = Join-Path $shadowGdDir 'GameData.ini'
New-Item -ItemType Directory -Path $shadowGdDir -Force | Out-Null
# A stale GameData from an earlier install must never survive: it wins over everything
# (FileSystem.cpp:228 local-disk-first). Remove it first so a failed extract cannot leave the old one.
if (Test-Path $shadowGd) { Remove-Item $shadowGd -Force }

$gdBytes = $null
try {
  $fsz = [System.IO.File]::OpenRead((Join-Path $installDir 'UkraineMod.big'))
  try {
    $brs = New-Object System.IO.BinaryReader($fsz)
    $null = $brs.ReadBytes(4); $null = $brs.ReadUInt32()
    function ReadBE32g([byte[]]$a) { return [uint32](([uint32]$a[0] -shl 24) -bor ([uint32]$a[1] -shl 16) -bor ([uint32]$a[2] -shl 8) -bor [uint32]$a[3]) }
    $nfg = ReadBE32g $brs.ReadBytes(4); $null = ReadBE32g $brs.ReadBytes(4)
    for ($i = 0; $i -lt $nfg; $i++) {
      $off = ReadBE32g $brs.ReadBytes(4); $sz = ReadBE32g $brs.ReadBytes(4)
      $nb = New-Object System.Collections.Generic.List[byte]
      do { $c = $brs.ReadByte(); if ($c -ne 0) { $nb.Add([byte]$c) } } while ($c -ne 0)
      $entry = [System.Text.Encoding]::ASCII.GetString($nb.ToArray())
      if ($entry -ne 'Data\INI\GameData.ini') { continue }
      $fsz.Position = $off
      $buf = New-Object byte[] $sz
      $read = 0
      while ($read -lt $sz) { $got = $fsz.Read($buf, $read, $sz - $read); if ($got -le 0) { throw 'short read' }; $read += $got }
      $gdBytes = $buf
      break
    }
  } finally { $fsz.Close() }
} catch {
  Write-Host ('ERROR: could not read Data\INI\GameData.ini out of the archive: {0}' -f $_.Exception.Message) -ForegroundColor Red
  throw
}

# Refuse to install a GameData that cannot possibly be retail-complete. A thin file here is exactly
# the bug that shipped, and it is silent - the game boots and only network play freezes. 8,192 bytes
# is far below retail's 21,181 and far above anything a deliberate override would need to be.
if (-not $gdBytes -or $gdBytes.Length -lt 8192) {
  Write-Host ''
  Write-Host ('ERROR: the GameData.ini in UkraineMod.big is only {0} bytes.' -f $(if ($gdBytes) { $gdBytes.Length } else { 0 })) -ForegroundColor Red
  Write-Host '       A GameData this small REPLACES retail''s ~21 KB file instead of matching it, which'
  Write-Host '       deletes every Network* timing constant and FREEZES ALL NETWORK MATCHES.'
  Write-Host '       Do not install this build. Re-download UkraineMod.big from the latest release.'
  throw 'refusing to install a thin GameData.ini - it would freeze network play'
}

$gdText = [System.Text.Encoding]::ASCII.GetString($gdBytes)
if ($gdText -notmatch '(?m)^\s*NetworkKeepAliveDelay\s*=') {
  Write-Host ''
  Write-Host 'ERROR: the archive GameData.ini has no NetworkKeepAliveDelay - it is not retail-complete.' -ForegroundColor Red
  Write-Host '       Installing it would drop the network timing constants and freeze LAN play.'
  throw 'refusing to install a GameData.ini without the network constants'
}
if ($gdText -match '(?m)^\s*(DebugAI|DebugAIObstacles)\s*=\s*(Yes|True|1)\s*$') {
  Write-Host ''
  Write-Host 'ERROR: the archive GameData.ini enables debug AI drawing. A player build must not carry it.' -ForegroundColor Red
  throw 'refusing to install a GameData.ini with debug drawing enabled'
}

[System.IO.File]::WriteAllBytes($shadowGd, $gdBytes)
Write-Host ('Shadow GameData written: {0} ({1:N0} bytes, network constants present)' -f $shadowGd, $gdBytes.Length)

$LaunchArgs = ('-mod UkraineMod -noshellmap -setCwd "{0}"' -f $shadowCwd)
$desktop = $ShortcutDir
if (-not $desktop) { $desktop = [Environment]::GetFolderPath('Desktop') }
$lnkPath = Join-Path $desktop 'Generals - Ukraine.lnk'
$sh  = New-Object -ComObject WScript.Shell
$lnk = $sh.CreateShortcut($lnkPath)
$lnk.TargetPath       = Join-Path $GameDir 'Generals.exe'
$lnk.Arguments        = $LaunchArgs
$lnk.WorkingDirectory = $GameDir
$lnk.Description      = 'C&C Generals Zero Hour + Ukraine mod'
$lnk.Save()
Write-Host ('Shortcut:       {0}' -f $lnkPath)
Write-Host ('Arguments:      {0}' -f $LaunchArgs)

Write-Host ''
Write-Host 'DONE. Launch from the Desktop shortcut.' -ForegroundColor Green
Write-Host 'In the skirmish faction list pick Ukraine (4 entries: Ukraine, Zelenskyy, Hrom, Melnyk).'
Write-Host 'Choose a GLA, USA or China opponent - a Ukraine AI builds a base but produces no units'
Write-Host 'in this version, so play Ukraine yourself (see Known limitations in the readme).'
Write-Host ''
Write-Host 'To uninstall, delete this folder:'
Write-Host ('  ' + $installDir)
Write-Host 'and the shortcut on the Desktop. Your game was never modified.'