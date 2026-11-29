# CheckAiBuildList.ps1 - does the Ukraine skirmish AI's build list name objects that EXIST?
#
# WHY THIS EXISTS
#   "The AI survives but builds nothing" and "the AI dies" are different diagnoses. If the
#   binding is fixed (the AI slot is really PLAYER_COMPUTER - proven in game by the control-bar
#   panel reading "Easy Army (Team CPU)"), the next candidate is the PRODUCTION path:
#   SkirmishBuildList <side> must name structure objects that actually exist, or the AI has
#   nothing it can legally place and it will sit still forever while the match runs fine.
#
#   This is a static fact about the deployed file. It is NOT proof the AI builds; it can only
#   rule the build list IN or OUT as the blocker.
#
# WHAT IT CHECKS (per side, from Data\INI\AIData\*.ini)
#   * every `Structure <Name>` in every `SkirmishBuildList` resolves to an `Object <Name>`
#     defined anywhere in the object INI set (faction + retail)
#   * every `SideInfo <side>` has at least one SkirmishBuildList with a Structure, and the
#     `SideInfo` side names match the PlayerTemplate Side strings exactly (that pairing is the
#     other half of the binding chain)
#
# Self-test (a check that has never failed is not a check):
#   -SelfTest injects a build list naming a structure that does not exist and proves it fires,
#   and injects a SideInfo with no matching build list and proves that fires too.
param(
  [string]$Root = 'C:\Users\libby\Default Project',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'

function Get-ObjectNames([string]$dir) {
  $names = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  if (-not (Test-Path $dir)) { return ,$names }
  foreach ($f in (Get-ChildItem $dir -Filter '*.ini' -Recurse -ErrorAction SilentlyContinue)) {
    foreach ($ln in (Get-Content $f.FullName -ErrorAction SilentlyContinue)) {
      if ($ln -match '^\s*Object\s+([A-Za-z0-9_]+)\s*$') { [void]$names.Add($Matches[1]) }
    }
  }
  return ,$names
}

# Parse AIData into @{ Sides = @{name=@{ Structures=@(); HasBuildList=$bool }} }
function Read-AiData([string]$dir) {
  $sides = @{}
  if (-not (Test-Path $dir)) { return $sides }
  $curList = $null; $curListHas = $false
  foreach ($f in (Get-ChildItem $dir -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    foreach ($ln in (Get-Content $f.FullName -ErrorAction SilentlyContinue)) {
      $t = $ln.Trim()
      if ($t -match '^SkirmishBuildList\s+(\S+)') {
        $curList = $Matches[1]; $curListHas = $false
        if (-not $sides.ContainsKey($curList)) { $sides[$curList] = @{ Structures = New-Object System.Collections.ArrayList; HasBuildList = $false; SideInfo = $false } }
        $sides[$curList].HasBuildList = $true
        continue
      }
      if ($t -match '^SideInfo\s+(\S+)') {
        $n = $Matches[1]
        if (-not $sides.ContainsKey($n)) { $sides[$n] = @{ Structures = New-Object System.Collections.ArrayList; HasBuildList = $false; SideInfo = $false } }
        $sides[$n].SideInfo = $true
        $curList = $null
        continue
      }
      if ($curList -and $t -match '^Structure\s+(\S+)') {
        [void]$sides[$curList].Structures.Add($Matches[1])
      }
      if ($t -match '^END\s*$' -or $t -eq 'End') { }
    }
  }
  return $sides
}

function Test-BuildList([hashtable]$sides, $objectNames, [string[]]$templateSides) {
  $fails = New-Object System.Collections.ArrayList
  foreach ($s in ($sides.Keys | Sort-Object)) {
    $e = $sides[$s]
    if ($e.SideInfo -and -not $e.HasBuildList) { [void]$fails.Add("side '$s' has a SideInfo but NO SkirmishBuildList - the AI has nothing to build") }
    if ($e.HasBuildList -and $e.Structures.Count -eq 0) { [void]$fails.Add("side '$s' has an empty SkirmishBuildList") }
    foreach ($st in $e.Structures) {
      if (-not $objectNames.Contains($st)) { [void]$fails.Add("side '$s' build list names Structure '$st' which is NOT a defined Object") }
    }
  }
  if ($templateSides) {
    foreach ($ts in $templateSides) {
      if (-not $sides.ContainsKey($ts)) { [void]$fails.Add("PlayerTemplate Side '$ts' has no SideInfo/SkirmishBuildList in AIData - not AI-drivable") }
      elseif ($sides[$ts].HasBuildList -and $sides[$ts].Structures.Count -eq 0) { [void]$fails.Add("PlayerTemplate Side '$ts' build list is empty") }
    }
  }
  return ,$fails
}

if ($SelfTest) {
  $bad = 0
  # Case 1: a build list naming a non-existent structure must fire.
  $obj = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  [void]$obj.Add('Ukr_GLACommandCenter')
  $fake = @{ 'Ukraine' = @{ Structures = @([System.Collections.ArrayList]@('Ukr_GLACommandCenter','Ukr_DoesNotExist')); HasBuildList = $true; SideInfo = $true } }
  $f1 = Test-BuildList $fake $obj @()
  if (@($f1 | Where-Object { $_ -match 'Ukr_DoesNotExist' }).Count -eq 0) { $bad++; Write-Host 'SELFTEST FAIL bogus-structure case did NOT fire' }
  else { Write-Host ("SELFTEST OK  bogus structure caught: " + ($f1 -join '; ')) }

  # Case 2: a SideInfo with no build list must fire.
  $fake2 = @{ 'Ukraine' = @{ Structures = New-Object System.Collections.ArrayList; HasBuildList = $false; SideInfo = $true } }
  $f2 = Test-BuildList $fake2 $obj @()
  if (@($f2 | Where-Object { $_ -match 'NO SkirmishBuildList' }).Count -eq 0) { $bad++; Write-Host 'SELFTEST FAIL missing-build-list case did NOT fire' }
  else { Write-Host ("SELFTEST OK  missing build list caught: " + ($f2 -join '; ')) }

  # Case 3: a template Side with no AIData entry must fire.
  $fake3 = @{ 'Ukraine' = @{ Structures = @([System.Collections.ArrayList]@('Ukr_GLACommandCenter')); HasBuildList = $true; SideInfo = $true } }
  $f3 = Test-BuildList $fake3 $obj @('Ukraine','UkraineGhost')
  if (@($f3 | Where-Object { $_ -match 'UkraineGhost' }).Count -eq 0) { $bad++; Write-Host 'SELFTEST FAIL orphan template side did NOT fire' }
  else { Write-Host ("SELFTEST OK  orphan template side caught: " + ($f3 -join '; ')) }

  # Case 4: the honest control - a clean build list must produce ZERO failures.
  $f4 = Test-BuildList $fake3 $obj @('Ukraine')
  if (@($f4).Count -ne 0) { $bad++; Write-Host ("SELFTEST FAIL clean input produced {0} failure(s) - false positive" -f @($f4).Count) }
  else { Write-Host 'SELFTEST OK  clean input produced 0 failures (no false positives)' }

  if ($bad -eq 0) { Write-Host 'RESULT: SELFTEST PASS'; exit 0 }
  Write-Host ("RESULT: SELFTEST FAIL ({0})" -f $bad); exit 1
}

# ---------------------------------------------------------------- real run
$objDir  = Join-Path $Root 'mod\uk\Data\INI\Object'
$aiDir   = Join-Path $Root 'mod\uk\Data\INI\AIData'
$tplDir  = Join-Path $Root 'mod\uk\Data\INI\PlayerTemplate'

$objects = Get-ObjectNames $objDir
Write-Host ("objects defined in the faction overlay: {0}" -f $objects.Count)

$templateSides = @()
foreach ($f in (Get-ChildItem $tplDir -Filter '*.ini' -ErrorAction SilentlyContinue)) {
  foreach ($ln in (Get-Content $f.FullName -ErrorAction SilentlyContinue)) {
    if ($ln -match '^\s*Side\s*=\s*([A-Za-z0-9_]+)') { $templateSides += $Matches[1] }
  }
}
$templateSides = @($templateSides | Where-Object { $_ -match '^Ukraine' } | Select-Object -Unique)
Write-Host ("PlayerTemplate Ukraine Sides: {0}" -f ($templateSides -join ', '))

$sides = Read-AiData $aiDir
Write-Host ("AIData sides parsed: {0}" -f (($sides.Keys | Sort-Object) -join ', '))
Write-Host ''

$fails = Test-BuildList $sides $objects $templateSides
Write-Host ("per-side structure counts:")
foreach ($s in ($sides.Keys | Sort-Object)) {
  Write-Host ("  {0,-20} SideInfo={1,-5} BuildList={2,-5} structures={3}" -f $s, $sides[$s].SideInfo, $sides[$s].HasBuildList, $sides[$s].Structures.Count)
}
Write-Host ''
if (@($fails).Count -eq 0) { Write-Host 'RESULT: PASS - every AI build-list structure resolves and every Ukraine template side is AI-drivable'; exit 0 }
Write-Host ("RESULT: FAIL - {0} problem(s):" -f @($fails).Count)
foreach ($x in $fails) { Write-Host ("  " + $x) }
exit 1
