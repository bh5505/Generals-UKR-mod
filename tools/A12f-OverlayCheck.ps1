# A12f-OverlayCheck.ps1 - does the regenerated capture overlay keep the SCIENCE_UkrRecon gate
# on Ukr_SpyDrone? (an overlay that strips it would make the leg trivially pass - not evidence)
$f = 'mod\work\capture\overlay\Data\INI\Object\zzCaptureObjects.ini'
$lines = [IO.File]::ReadAllLines($f)
$inBlock = $false
$name = ''
$cost = ''; $time = ''; $prereqScience = ''; $prereqObject = ''
foreach ($l in $lines) {
  if ($l -match '^Object\s+(\S+)') { $inBlock = ($Matches[1] -eq 'Ukr_SpyDrone'); $name = $Matches[1] }
  elseif ($inBlock) {
    if ($l -match '^\s*BuildCost\s*=\s*(\S+)') { $cost = $Matches[1] }
    if ($l -match '^\s*BuildTime\s*=\s*(\S+)') { $time = $Matches[1] }
    if ($l -match '^\s*Science\s*=\s*(\S+)') { $prereqScience = $Matches[1] }
    if ($l -match '^\s*Object\s*=\s*(\S+)') { $prereqObject = $Matches[1] }
    if ($l -match '^End\s*$') { $inBlock = $false }
  }
}
Write-Host '=== Ukr_SpyDrone in the capture overlay ==='
Write-Host ('  BuildCost        = ' + $cost)
Write-Host ('  BuildTime        = ' + $time)
Write-Host ('  Prereq Science   = ' + $prereqScience + '   <- must remain SCIENCE_UkrRecon for a valid test')
Write-Host ('  Prereq Object    = ' + $prereqObject)
Write-Host ''
Write-Host '=== Airfield command set in overlay ==='
Select-String -Path $f -Pattern 'CommandSet = UkrCap' | ForEach-Object { Write-Host ('  ' + $_.Line.Trim()) }
Write-Host '=== does the overlay define an Airfield capture set? ==='
Select-String -Path 'mod\work\capture\overlay\Data\INI\CommandSet\zzCaptureSets.ini' -Pattern 'Airfield' | ForEach-Object { Write-Host ('  ' + $_.Line.Trim()) }
Write-Host '=== Ukr_Airfield CommandSet in overlay ==='
$inBlock = $false
foreach ($l in $lines) {
  if ($l -match '^Object\s+(\S+)') { $inBlock = ($Matches[1] -eq 'Ukr_Airfield') }
  elseif ($inBlock) {
    if ($l -match '^\s*BuildCost\s*=' -or $l -match '^\s*BuildTime\s*=' -or $l -match '^\s*CommandSet\s*=') { Write-Host ('  ' + $l.Trim()) }
    if ($l -match '^End\s*$') { $inBlock = $false }
  }
}
