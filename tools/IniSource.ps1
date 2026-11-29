# IniSource.ps1 — shared resolver for the faction INI source. Dot-source this; do not reimplement.
#
# The faction used to live in one file, `Object\UkraineFaction.ini` (22,095 lines / 68 blocks).
# It is now split into `Object\Ukr-NNN_<Object>.ini` by `tools\SplitFactionIni.ps1`, so that each
# object is an independent write lane instead of every agent queueing behind one 1,300-line file.
# Filename order reproduces the original line order exactly (the split tool self-tests that).
#
# Every gate that reads the faction must resolve through here, so the single-file and split trees
# behave identically. Pass either the Object directory, the old file path, or a glob.

$script:IniSourceRoot = $PSScriptRoot

function Resolve-FactionIni([string]$p, [string]$Root = '') {
  if (-not $Root) { $Root = $script:IniSourceRoot; $Root = Split-Path -Parent $Root }
  if (-not $p) { $p = Join-Path $Root 'mod\uk\Data\INI\Object' }

  if (Test-Path $p -PathType Container) {
    $files = @(Get-ChildItem $p -Filter '*.ini' | Where-Object {
      $_.Name -match '^Ukr-\d{3}_' -or $_.Name -eq 'UkraineFaction.ini'
    } | Sort-Object Name)
    if ($files.Count -eq 0) { throw "no faction INI found in directory: $p" }
    return @($files | ForEach-Object { $_.FullName })
  }
  if (Test-Path $p -PathType Leaf) {
    # a retired single file: fall back to the split tree beside it
    if ($p -match 'UkraineFaction\.ini$') {
      $dir = Split-Path -Parent $p
      $split = @(Get-ChildItem $dir -Filter 'Ukr-*.ini' -ErrorAction SilentlyContinue | Sort-Object Name)
      if ($split.Count -gt 0) { return @($split | ForEach-Object { $_.FullName }) }
    }
    return @((Resolve-Path $p).Path)
  }
  $g = @(Get-ChildItem $p -ErrorAction SilentlyContinue | Sort-Object Name)
  if ($g.Count -gt 0) { return @($g | ForEach-Object { $_.FullName }) }
  throw "faction INI source not found: $p"
}

# Read the faction as one logical line array, preserving original order.
function Read-FactionIni([string]$p, [string]$Root = '') {
  $files = Resolve-FactionIni $p $Root
  $all = New-Object System.Collections.ArrayList
  foreach ($f in $files) {
    foreach ($l in [System.IO.File]::ReadAllLines($f)) { [void]$all.Add($l) }
  }
  return ,$all.ToArray()
}
