# gen-eva.ps1 - generate a complete Data\INI\Eva.ini with Ukraine sides added.
#
# WHY A FULL FILE, NOT A PATCH:
#   Eva::newEvaCheckInfo() returns NULL when an EvaEvent name already exists
#   (GeneralsMD\...\Eva.cpp:167-172) and INI::parseEvaEvent returns early
#   (Eva.cpp:169-171). A second `EvaEvent UnitLost` block is therefore SILENTLY
#   DISCARDED. And Data\INI\Eva\ subdirectory files load AFTER the bare
#   Data\INI\Eva.ini (INI.cpp:206-220), so they arrive too late either way.
#   The only way to add sides is to replace the whole file.
#
#   A loose file at Data\INI\Eva.ini in the mod overlay wins over the archive
#   copy by path (FileSystem.cpp:207-253 tries TheLocalFileSystem first; then
#   ArchiveFileSystem picks instance 0, and loadMods uses overwrite=TRUE so the
#   mod's entry is inserted first - BIGFileSystem.cpp:266-289,
#   ArchiveFileSystem::loadIntoDirectoryTree / get_range).
#
# INPUT : mod\work\inizzh\Data\INI\Eva.ini   (base, pristine)
# OUTPUT: mod\work\audio\fragments\Eva.ini   (complete replacement)
#
# Then the orchestrator copies that to  mod\uk\Data\INI\Eva.ini
#
# ASCII-only (project rule). Cyrillic, if ever needed, via [char] codepoints.

param(
  [string]$In  = 'mod\work\inizzh\Data\INI\Eva.ini',
  [string]$Out = 'mod\work\audio\fragments\Eva.ini',
  [switch]$Ukrainian
)
$ErrorActionPreference = 'Stop'

# Our four side strings. Must match PlayerTemplate `Side =` EXACTLY
# (UkrainePlayerTemplate.ini:12,45,78,111) - Eva.cpp:514 uses compareNoCase so
# case is forgiving, but we keep them verbatim to avoid confusion.
$sides = @('Ukraine','UkraineZelenskyy','UkraineHrom','UkraineMelnyk')

$lines = Get-Content -LiteralPath $In
# NOTE: do not name this variable $out - the [string]$Out parameter above
# type-constrains that name, and the List would be silently coerced to a string.
$buf   = New-Object System.Collections.Generic.List[string]

# --- pass 1: find each EvaEvent's GLA sound, so our sides mirror it ----------
# We walk the file tracking the current EvaEvent and the current Side, exactly
# like the engine's parser. Note the PowerShell trap: `-match` overwrites
# $matches, so capture into a variable immediately, never re-match before use.
$glaSound = @{}          # eventName -> sound event name ('' if none seen)
$curEv    = $null
$curSide  = $null
foreach ($l in $lines) {
  if ($l -match '^EvaEvent\s+(\S+)') {
    $curEv = $matches[1]; $curSide = $null
    if (-not $glaSound.ContainsKey($curEv)) { $glaSound[$curEv] = '' }
    continue
  }
  if ($l -match '^\s*Side\s*=\s*(\S+)') {
    $curSide = $matches[1]
    continue
  }
  if ($l -match '^\s*Sounds\s*=\s*(\S+)') {
    $snd = $matches[1]
    if ($curEv -and $curSide -like 'GLA*' -and $glaSound[$curEv] -eq '') {
      $glaSound[$curEv] = $snd
    }
    continue
  }
}

# Events whose body is entirely commented out carry no GLA entry. For those we
# deliberately emit nothing for our sides: the base file has no live SideSounds
# for anybody, and inventing new EVA channels is out of scope. Verified list:
#   SuperweaponDetected_Own_ParticleCannon, SuperweaponDetected_Own_Nuke,
#   SuperweaponDetected_Own_ScudStorm, SuperweaponDetected_Ally_ParticleCannon,
#   SuperweaponDetected_Ally_Nuke, SuperweaponDetected_Ally_ScudStorm

$report = New-Object System.Collections.Generic.List[string]

# In -Ukrainian mode, discover which clips gen-eva-tts.ps1 actually produced, so
# we never reference a DialogEvent that does not exist. Parliament: read the
# generated INI rather than assuming the full set.
$script:ukrEvents = @()
if ($Ukrainian) {
  $ukrIni = Join-Path (Join-Path $PSScriptRoot 'tts') 'EvaUkrainian.ini'
  if (-not (Test-Path $ukrIni)) {
    throw "-Ukrainian requested but $ukrIni is missing. Run gen-eva-tts.ps1 first."
  }
  $script:ukrEvents = @([regex]::Matches((Get-Content $ukrIni -Raw), '(?m)^DialogEvent\s+(\S+)') | ForEach-Object { $_.Groups[1].Value })
  Write-Host ("  Ukrainian clips available: {0}" -f $script:ukrEvents.Count)
}

$curEv  = $null
$inBlock = $false
$emitted = 0
$skipped = 0

foreach ($l in $lines) {
  $buf.Add($l)

  if ($l -match '^EvaEvent\s+(\S+)') {
    $curEv = $matches[1]
    $inBlock = $true
    $skipped = 0
    continue
  }

  # Close of an EvaEvent block: the first bare `End` at column 0 after the
  # header. Nested SideSounds blocks are indented, so `^End` is unambiguous
  # here (verified against the base file).
  if ($inBlock -and $l -match '^End\s*$') {
    $snd = $glaSound[$curEv]
    # In -Ukrainian mode every event that has a synthesised clip gets it, even
    # where base GLA used NoSound (we synthesised BuildingLost/BuildingSabotaged
    # deliberately: a silent "building lost" is a missed information channel).
    $ukr = ('EvaUkr_' + $curEv)
    if ($Ukrainian -and ($script:ukrEvents -contains $ukr)) {
      foreach ($s in $sides) {
        $buf.Add('')
        $buf.Add('  SideSounds')
        $buf.Add('    Side = ' + $s)
        $buf.Add('    Sounds = ' + $ukr)
        $buf.Add('  End')
        $emitted++
      }
      $report.Add(('{0,-42} -> {1}  [UKRAINIAN]' -f $curEv, $ukr))
    } elseif ($snd -ne $null -and $snd -ne '') {
      foreach ($s in $sides) {
        $buf.Add('')
        $buf.Add('  SideSounds')
        $buf.Add('    Side = ' + $s)
        $buf.Add('    Sounds = ' + $snd)
        $buf.Add('  End')
        $emitted++
      }
      $report.Add(('{0,-42} -> {1}' -f $curEv, $snd))
    } else {
      $report.Add(('{0,-42} -> (no GLA entry, left silent)' -f $curEv))
      $skipped++
    }
    $inBlock = $false
    $curEv = $null
    continue
  }
}

$buf | Set-Content -LiteralPath $Out -Encoding ASCII

Write-Host ("Wrote {0}" -f $Out)
Write-Host ("  SideSounds blocks emitted : {0}  ({1} events x {2} sides)" -f $emitted, ($emitted/$sides.Count), $sides.Count)
Write-Host ("  Events left unchanged     : {0}" -f $skipped)
Write-Host ''
$report | ForEach-Object { Write-Host ('  ' + $_) }
