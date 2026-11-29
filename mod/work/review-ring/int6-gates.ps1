# int6-gates.ps1 - run the gate suite one gate at a time, logging incrementally.
# WHY: Run-GateSuite.ps1 buffers every child process and produced a 0-byte log twice under fleet
# load; a killed run then reports nothing at all. This writes one line per gate immediately, so a
# truncated run is still evidence. Same gate list as Run-GateSuite.ps1 (kept in sync by hand).
$ErrorActionPreference = 'Continue'
# this script lives in mod\work\review-ring -> the project root is three levels up
$root = Split-Path (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent) -Parent
$tools = Join-Path $root 'tools'
$log = Join-Path $PSScriptRoot 'int6-gates.log'
if (Test-Path $log) { Remove-Item $log -Force }

$gates = @(
  'CheckSubObjects','ValidateFaction','ValidateBuildable','ValidateCommandSets',
  'CheckTextCoverage','CheckCombatModules','CheckCombatWiring','CheckShipHygiene',
  'IniSanity','CheckModuleFields','CheckObjectFields','CheckDuplicates','CheckDisplayNames',
  'CheckUiRefs','CheckReferences','CheckEvaBlocks','CheckMappedImageLoadPath',
  'CheckMappedImageRects','CheckW3DFatal','CheckWndRefs','CheckW3DDrawRules',
  'CheckIniFields','CheckBalance','CheckBlockNesting','CheckLoadOrder','CheckRetailTwins',
  'Check-PlaceholderArt','Check-DuplicateCameos','Check-RandomSlotFactions','CheckOrphans','CheckReachability','CheckBigPayloads',
  'CheckSkirmishTeams','CheckAIHasArmy','Resolve-TeamConditions','CheckReservedNames'
)

$pass = 0; $fail = 0; $err = 0; $miss = 0
foreach ($g in $gates) {
  $p = Join-Path $tools ($g + '.ps1')
  if (-not (Test-Path $p)) { Add-Content $log ("MISSING  {0}" -f $g); $miss++; continue }
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $out = $null
  try {
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $p 2>&1
  } catch {
    $out = @('EXCEPTION: ' + $_.Exception.Message)
  }
  $sw.Stop()
  $resLine = ($out | Select-String 'RESULT:').Line
  if (-not $resLine) {
    $errLine = ($out | Select-String 'Exception|not recognized|ParameterBinding|Cannot find' | Select-Object -First 1).Line
    Add-Content $log ("ERRORED  {0,-26} {1}s  {2}" -f $g, [int]$sw.Elapsed.TotalSeconds, $(if ($errLine) { $errLine.Trim() } else { 'no RESULT line' }))
    $err++
  } elseif ($resLine -match 'RESULT:\s*(PASS|CLEAN)') {
    Add-Content $log ("PASS     {0,-26} {1}s  {2}" -f $g, [int]$sw.Elapsed.TotalSeconds, $resLine.Trim())
    $pass++
  } else {
    Add-Content $log ("FAIL     {0,-26} {1}s  {2}" -f $g, [int]$sw.Elapsed.TotalSeconds, $resLine.Trim())
    $fail++
  }
}
Add-Content $log ''
Add-Content $log ("gates={0} PASS={1} FAIL={2} ERRORED={3} MISSING={4}" -f $gates.Count, $pass, $fail, $err, $miss)
if (($fail + $err + $miss) -eq 0) { Add-Content $log 'SUITE: PASS' } else { Add-Content $log 'SUITE: FAIL' }
