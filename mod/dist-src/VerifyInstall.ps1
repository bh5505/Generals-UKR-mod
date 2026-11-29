# VerifyInstall.ps1 - "is my install broken?" in one line. Never launches the game.
#
# WHY THIS EXISTS
#   Every failure this project actually shipped looked identical from the player's chair: double-click
#   the shortcut, get "Technical Difficulties" or a silent exit. The causes were completely different:
#     * the installed .big was not the archive that was tested   (CheckDeployParity.ps1's story)
#     * the shortcut pointed at a Generals.exe that is not Zero Hour
#     * the shortcut carried the wrong flags
#     * a scratch .big sat where the engine would load it too
#   None of those need the game to run to detect, and none of them are visible to a person who has
#   never seen this project. So this script answers them mechanically and prints PASS or FAIL.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File VerifyInstall.ps1
#   powershell -NoProfile -ExecutionPolicy Bypass -File VerifyInstall.ps1 -GameDir "D:\Games\GeneralsZH"
#
# It also runs from the distribution folder next to Install-UkraineMod.bat, where the reference
# archive is the UkraineMod.big you downloaded rather than the project's mod\dist build.
param(
  [string]$GameDir,
  [string]$UserData,
  [string]$ReferenceBig,
  [string]$ShortcutPath,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'

# The flags the shortcut is REQUIRED to carry. Kept byte-identical to tools\DeployMod.ps1 and
# mod\dist-src\Install-UkraineMod.ps1; the reasoning is in mod\work\LAUNCH-INTEGRITY.md.
$ExpectedModArg   = 'UkraineMod'
$ExpectedNoShell  = '-noshellmap'
$UkraineModArgName = $ExpectedModArg

$fail = New-Object System.Collections.Generic.List[string]
$warn = New-Object System.Collections.Generic.List[string]

function Note([string]$s) { if (-not $Quiet) { Write-Host $s } }
function Pass([string]$s) { if (-not $Quiet) { Write-Host ('  PASS  ' + $s) } }
function Fail([string]$s) { $script:fail.Add($s); if (-not $Quiet) { Write-Host ('  FAIL  ' + $s) -ForegroundColor Red } }
function Warn([string]$s) { $script:warn.Add($s); if (-not $Quiet) { Write-Host ('  WARN  ' + $s) -ForegroundColor Yellow } }

# ---------------------------------------------------------------- locate the reference archive
# Search order: explicit -ReferenceBig, the project tree (mod\dist), then next to this script (the
# friend's download folder).
$scriptDir = $PSScriptRoot
if (-not $scriptDir) { $scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path }

$repoRoot = $null
if ((Split-Path -Leaf $scriptDir) -eq 'tools') { $repoRoot = Split-Path -Parent $scriptDir }

$refCandidates = New-Object System.Collections.Generic.List[string]
if ($ReferenceBig) { $refCandidates.Add($ReferenceBig) }
if ($repoRoot) { $refCandidates.Add((Join-Path $repoRoot 'mod\dist\UkraineMod.big')) }
$refCandidates.Add((Join-Path $scriptDir 'UkraineMod.big'))
$refCandidates.Add((Join-Path (Split-Path -Parent $scriptDir) 'UkraineMod.big'))

$ref = $null
foreach ($c in $refCandidates) {
  if ($c -and (Test-Path -LiteralPath $c)) { $ref = (Resolve-Path -LiteralPath $c).Path; break }
}

# ---------------------------------------------------------------- locate userData
if (-not $UserData) {
  $UserData = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
}
$installDir = Join-Path $UserData $UkraineModArgName

# ---------------------------------------------------------------- the shortcut
$lnk = $null
$lnkPath = $null
$desktop = [Environment]::GetFolderPath('Desktop')
$preferred = Join-Path $desktop 'Generals - Ukraine.lnk'
if ($ShortcutPath) {
  if (Test-Path -LiteralPath $ShortcutPath) { $lnkPath = (Resolve-Path -LiteralPath $ShortcutPath).Path }
} elseif (Test-Path -LiteralPath $preferred) {
  $lnkPath = $preferred
} else {
  # fall back to any Desktop shortcut that targets Generals.exe, so a renamed one still verifies
  $shProbe = New-Object -ComObject WScript.Shell
  foreach ($f in @(Get-ChildItem $desktop -Filter '*.lnk' -ErrorAction SilentlyContinue)) {
    try {
      $probe = $shProbe.CreateShortcut($f.FullName)
      if ($probe.TargetPath -and (Split-Path -Leaf $probe.TargetPath) -ieq 'Generals.exe') {
        $lnkPath = $f.FullName; break
      }
    } catch { }
  }
}
if ($lnkPath) {
  $sh = New-Object -ComObject WScript.Shell
  $lnk = $sh.CreateShortcut($lnkPath)
}

# if the caller gave no -GameDir, trust the shortcut: that is the directory the engine will run in
$effectiveGameDir = $GameDir
if (-not $effectiveGameDir -and $lnk -and $lnk.TargetPath) {
  $effectiveGameDir = Split-Path -Parent $lnk.TargetPath
}

Note '=== Ukraine mod install check ==='
if ($ref) { Note ('reference archive : ' + $ref) } else { Note 'reference archive : NOT FOUND' }
Note ('user data folder  : ' + $UserData)
if ($lnkPath) { Note ('shortcut          : ' + $lnkPath) } else { Note 'shortcut          : NOT FOUND' }
Note ''

# ================================================================ 1. the installed archive
Note '[1] installed overlay'
$instBig = Join-Path $installDir 'UkraineMod.big'
if (-not (Test-Path -LiteralPath $instBig)) {
  Fail ("not installed: $instBig is missing")
} else {
  $instLen = (Get-Item -LiteralPath $instBig).Length
  if ($instLen -lt 1MB) {
    Fail ("installed archive is only {0:N0} bytes - truncated or a placeholder" -f $instLen)
  } else {
    Pass ("installed archive present ({0:N0} bytes)" -f $instLen)
  }

  # structural sanity: a BIGF header whose declared size equals the file size
  try {
    $fs = [System.IO.File]::OpenRead($instBig)
    try { $hdr = New-Object byte[] 16; $null = $fs.Read($hdr, 0, 16) } finally { $fs.Dispose() }
    $sig = [System.Text.Encoding]::ASCII.GetString($hdr, 0, 4)
    # archiveFileSize is LITTLE endian (BIGFileSystem.cpp:51)
    $declared = [int]$hdr[4] + ([int]$hdr[5] * 256) + ([int]$hdr[6] * 65536) + ([int]$hdr[7] * 16777216)
    if ($sig -ne 'BIGF') { Fail ("installed archive is not a BIG archive (signature '$sig')") }
    elseif ($declared -ne $instLen) { Fail ("installed archive is truncated: header says {0:N0} bytes, file is {1:N0}" -f $declared, $instLen) }
    else { Pass 'installed archive header is intact (BIGF, size matches)' }
  } catch {
    Fail ('could not read the installed archive: ' + $_.Exception.Message)
  }

  # the archive being played must be the archive that was built
  if (-not $ref) {
    Fail 'no reference UkraineMod.big found, so "installed == built" cannot be proven'
  } elseif ((Test-Path -LiteralPath $instBig)) {
    $instHash = (Get-FileHash -LiteralPath $instBig -Algorithm SHA256).Hash
    $refHash = (Get-FileHash -LiteralPath $ref -Algorithm SHA256).Hash
    if ($instHash -ne $refHash) {
      Fail 'installed archive does NOT match the built/downloaded one - you are playing a stale build'
    } else {
      Pass ('installed archive matches reference (' + $instHash.Substring(0,16) + ')')
    }
  }
}

# ================================================================ 2. the shortcut
Note ''
Note '[2] desktop shortcut'
if (-not $lnkPath) {
  Fail 'no Desktop shortcut found (run Install-UkraineMod.bat, or DeployMod.ps1)'
} else {
  $target = $lnk.TargetPath
  if (-not $target) {
    Fail 'shortcut has no target'
  } elseif (-not (Test-Path -LiteralPath $target)) {
    Fail ("shortcut points at a file that does not exist: $target")
  } elseif ((Split-Path -Leaf $target) -ine 'Generals.exe') {
    Fail ("shortcut points at '$target' - expected Generals.exe")
  } else {
    Pass ("shortcut target exists: $target")

    # a Generals.exe in the wrong folder starts the wrong game (the EA launcher stub, or Generals 1)
    $targetDir = Split-Path -Parent $target
    if (Test-Path -LiteralPath (Join-Path $targetDir 'INIZH.big')) {
      Pass 'shortcut target is the Zero Hour engine folder (INIZH.big present)'
    } else {
      Fail ("shortcut target folder has no INIZH.big, so '$target' is not the Zero Hour game: $targetDir")
    }
    if ($lnk.WorkingDirectory -and $lnk.WorkingDirectory.TrimEnd('\') -ine $targetDir.TrimEnd('\')) {
      Warn ("shortcut working directory is '$($lnk.WorkingDirectory)' but the exe lives in '$targetDir'")
    }
  }

  # arguments: -mod <name> must be present, point at the installed folder, and be shellmap-free
  $argText = ''
  if ($lnk.Arguments) { $argText = $lnk.Arguments }
  # Tokenise with quote awareness. A naive -split '\s+' breaks ANY quoted path, and the engine's own
  # user-data folder is "Command and Conquer Generals Zero Hour Data" - the default install path
  # therefore contains spaces. Splitting on whitespace makes the -setCwd value '...\Documents\Command'
  # and a perfectly good shortcut fails the check. The installer always wraps the value in double
  # quotes, so honour them and keep a quoted value as ONE token.
  $tokens = New-Object System.Collections.Generic.List[string]
  foreach ($m in [regex]::Matches($argText, '"([^"]*)"|(\S+)')) {
    if ($m.Groups[1].Success) { $tokens.Add($m.Groups[1].Value) } else { $tokens.Add($m.Groups[2].Value) }
  }
  $modValue = $null
  $hasNoShell = $false
  for ($i = 0; $i -lt $tokens.Count; $i++) {
    if ($tokens[$i] -ieq '-mod' -and ($i + 1) -lt $tokens.Count) { $modValue = $tokens[$i + 1] }
    if ($tokens[$i] -ieq $ExpectedNoShell) { $hasNoShell = $true }
  }

  if (-not $modValue) {
    Fail ("shortcut arguments lack '-mod $ExpectedModArg' (are: '$argText')")
  } elseif ($modValue -ine $ExpectedModArg) {
    Fail ("shortcut passes '-mod $modValue' but the overlay is installed as '$ExpectedModArg'")
  } else {
    Pass ("shortcut passes -mod $modValue")
  }

  if (-not $hasNoShell) {
    Fail ("shortcut lacks $ExpectedNoShell - on this install that can make the game exit by itself, which looks like a crash")
  } else {
    Pass ('shortcut passes ' + $ExpectedNoShell)
  }

  # -setCwd is REQUIRED and must be present. Two separate claims have been made about why; only the
  # second survives the evidence, so state it precisely rather than repeating the retracted one.
  #
  # RETRACTED (do not cite SETCWD-DOES-NOT-WORK.md): "-setCwd moves the CWD off the only archive root,
  # so zero archives load and init throws". The registry part is true - this machine's key carries only
  # Language, MapPackVersion, Version and Proxy, so BIGFileSystem.cpp:98 never runs -
  # but the conclusion was wrong. -mod is parsed AFTER FileSystem::init (CommandLine.cpp:1212 ->
  # GameEngine.cpp:395) and loadMods() then loads <userData>\UkraineMod\*.big with overwrite=TRUE
  # (BIGFileSystem.cpp:286), so OUR archive supplies whatever init wanted. A cwd with zero retail
  # archives does boot. See SETCWD-CORRECTION-2.md.
  #
  # THE ACTUAL REASON -setCwd IS REQUIRED: a stock SkirmishScripts.scb sits LOOSE in the install
  # (<install>\Data\Scripts\, verified present, 2,272,629 bytes, and it differs from ours). Loose local
  # files outrank archives (FileSystem.cpp:228 then :250), so without -setCwd the engine reads the
  # stock file and silently discards the mod's skirmish script. -setCwd is parsed BEFORE
  # FileSystem::init (CommandLine.cpp:1196 -> WorkingDirectory.cpp:56), so pointing the CWD at a folder
  # holding only our Data\Scripts makes ours the file that wins - without writing to Program Files.
  #
  # WARNINGS must stay off for this: the goal is to make the .scb reachable, not to claim the AI is
  # fixed. Whether the .scb changes match behaviour is still unproven (SETCWD-CORRECTION-2.md).
  $hasSetCwd = ($tokens -contains '-setCwd')
  if (-not $hasSetCwd) {
    Fail 'shortcut lacks -setCwd - the stock loose Data\Scripts\SkirmishScripts.scb would win and the mod skirmish script would never load'
  } else {
    $setCwdValue = ''
    for ($i = 0; $i -lt $tokens.Count; $i++) {
      if ($tokens[$i] -ieq '-setCwd' -and ($i + 1) -lt $tokens.Count) { $setCwdValue = $tokens[$i + 1] }
    }
    if (-not $setCwdValue) {
      Fail '-setCwd is present but has no folder value'
    } elseif (-not (Test-Path -LiteralPath $setCwdValue)) {
      Fail ("-setCwd points at a folder that does not exist: $setCwdValue")
    } elseif (-not (Test-Path -LiteralPath (Join-Path $setCwdValue 'Data\Scripts\SkirmishScripts.scb'))) {
      Fail ("-setCwd folder has no Data\Scripts\SkirmishScripts.scb, so it achieves nothing: $setCwdValue")
    } else {
      Pass ('shortcut passes -setCwd with a staged SkirmishScripts.scb')
    }
  }

  # flags that look helpful but are inert or misleading here (see LAUNCH-INTEGRITY.md)
  if ($argText -match '(?i)-buildmapcache') {
    Warn '-buildMapCache does nothing in this release build'
  }
  if ($argText -match '(?i)-xres|-yres') {
    Warn '-xres/-yres are overridden by options.ini Resolution, so they will not take effect'
  }
}

# ================================================================ 3. nothing may shadow the overlay
Note ''
Note '[3] shadowing archives'
$shadow = New-Object System.Collections.Generic.List[string]

# The engine loads *.big ONLY from: the exe's working directory, the Generals-1 InstallPath in the
# registry, and the -mod target. It never bulk-scans userData, so stray folders there are inert -
# but they are still reported, because a scratch archive is how a wrong build gets tested and shipped.
if (Test-Path -LiteralPath $UserData) {
  foreach ($d in @(Get-ChildItem -LiteralPath $UserData -Directory -ErrorAction SilentlyContinue)) {
    if ($d.Name -ieq 'UkraineMod') { continue }
    foreach ($b in @(Get-ChildItem -LiteralPath $d.FullName -Filter '*.big' -Recurse -File -ErrorAction SilentlyContinue)) {
      $shadow.Add($b.FullName)
    }
  }
}

# Anything else inside the mod folder IS loaded, because -mod points at a directory and the engine
# loads every *.big under it (BIGFileSystem.cpp:284-289).
if (Test-Path -LiteralPath $installDir) {
  foreach ($b in @(Get-ChildItem -LiteralPath $installDir -Filter '*.big' -File -ErrorAction SilentlyContinue)) {
    if ($b.Name -ine 'UkraineMod.big') { $shadow.Add($b.FullName) }
  }
}

# A .big beside Generals.exe is loaded BEFORE the overlay, so it can shadow our files.
$stock = @('AudioEnglishZH.big','AudioZH.big','EnglishZH.big','Gensec.big','GensecZH.big','INIZH.big',
           'MapsZH.big','Music.big','MusicZH.big','PatchZH.big','ShadersZH.big','SpeechEnglishZH.big',
           'SpeechZH.big','TerrainZH.big','TexturesZH.big','W3DEnglishZH.big','W3DZH.big','WindowZH.big')
if ($effectiveGameDir -and (Test-Path -LiteralPath $effectiveGameDir)) {
  foreach ($b in @(Get-ChildItem -LiteralPath $effectiveGameDir -Filter '*.big' -File -ErrorAction SilentlyContinue)) {
    if ($stock -notcontains $b.Name) { $shadow.Add($b.FullName) }
  }
}

if ($shadow.Count -eq 0) {
  Pass 'no shadowing *.big found (mod folder, userData scratch folders, game folder)'
} else {
  foreach ($s in $shadow) { Fail ("shadowing archive: $s") }
}

# ================================================================ [4] LAN map-transfer copies
# The install publishes the 22 patched maps into <userData>\Maps because that is the ONLY place the
# engine will send a map from: WouldMapTransfer is mapName.startsWithNoCase(getUserMapDir())
# (MapUtil.cpp:722-725) and getUserMapDir() is literally "Maps" under user data (MapUtil.cpp:320).
# A peer without these cannot be sent the map, is marked "no map", and the host cannot start
# (LanGameOptionsMenu.cpp:341-347). This check exists because the failure is invisible until LAN night.
Note ''
Note '[4] LAN map-transfer copies'
$userMaps = Join-Path $UserData 'Maps'
$expectedMaps = 22
if (-not (Test-Path -LiteralPath $userMaps)) {
  Warn ('no Maps folder at {0} - LAN guests cannot be sent a map; re-run the installer' -f $userMaps)
} else {
  # RECURSIVE, and it has to be: the engine requires a map to sit in a subfolder OF THE SAME NAME as
  # the file (loadMapsFromDisk, MapUtil.cpp:554-562 - enforced with strcmp on the parent folder name,
  # via a DEBUG_CRASH that release builds compile out, so a flat 'Maps\X.map' fails silently). The
  # installer therefore writes 'Maps\<name>\<name>.map'. A top-only count reports 0 on a good install.
  $mapFiles = @(Get-ChildItem -LiteralPath $userMaps -Recurse -Filter '*.map' -File -ErrorAction SilentlyContinue)
  if ($mapFiles.Count -eq 0) {
    Warn ('no .map files anywhere under {0} - LAN guests cannot be sent a map; re-run the installer' -f $userMaps)
  } elseif ($mapFiles.Count -lt $expectedMaps) {
    Warn ('only {0} of {1} transferable maps present under {2} - re-run the installer' -f $mapFiles.Count, $expectedMaps, $userMaps)
  } else {
    Pass ('{0} transferable maps published for LAN (Maps folder)' -f $mapFiles.Count)
  }
  # Each map must sit in a folder of its own name, or the engine ignores it without a word.
  $misplaced = @($mapFiles | Where-Object {
    (Split-Path $_.DirectoryName -Leaf) -ne [IO.Path]::GetFileNameWithoutExtension($_.Name)
  })
  if ($misplaced.Count -gt 0) {
    Warn ('{0} map(s) are not in a same-named subfolder, so the engine will silently ignore them: {1}' -f $misplaced.Count, (($misplaced | ForEach-Object { $_.Name }) -join ', '))
  }
  # A stray file whose NAME begins with "Maps" satisfies the engine's prefix test, because
  # getUserMapDir() has no trailing separator. It is never meant to be here, so say so.
  foreach ($stray in @(Get-ChildItem -LiteralPath $UserData -File -ErrorAction SilentlyContinue |
                       Where-Object { $_.Name -match '(?i)^Maps' })) {
    Warn ('stray file in user data begins with "Maps" and can satisfy the engine map-prefix test: {0}' -f $stray.Name)
  }
  # Non-map junk here is readable by a joining peer; it is not fatal, but it is not supposed to exist.
  $nonMap = @(Get-ChildItem -LiteralPath $userMaps -Recurse -File -ErrorAction SilentlyContinue |
              Where-Object { $_.Extension -notmatch '(?i)^\.map$' })
  if ($nonMap.Count -gt 0) {
    Warn ('{0} non-map file(s) in the Maps folder - tell the user to remove them: {1}' -f $nonMap.Count, (($nonMap | ForEach-Object { $_.Name }) -join ', '))
  }
}

# ================================================================ verdict
Note ''
if ($fail.Count -eq 0) {
  if ($warn.Count -gt 0) { Write-Host ('PASS  ({0} warning(s) - see above)' -f $warn.Count) -ForegroundColor Green }
  else { Write-Host 'PASS' -ForegroundColor Green }
  exit 0
} else {
  Write-Host ('FAIL  ({0} problem(s))' -f $fail.Count) -ForegroundColor Red
  if (-not $Quiet) {
    Write-Host ''
    Write-Host 'What to try, in order:'
    Write-Host '  1. Re-run Install-UkraineMod.bat (it repairs the shortcut and reinstalls the archive).'
    Write-Host '  2. Delete the shadowing archives listed above.'
    Write-Host '  3. Still failing? Send this output with the file list of:'
    Write-Host ('     ' + $UserData)
  }
  exit 1
}
