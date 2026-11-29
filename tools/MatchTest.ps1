# MatchTest.ps1 - launch the game INTO A REAL MATCH (not just the shell) with the mod,
# then judge the result. This is the validation gap that let the tier-1 bug ship:
# the old oracle only proved "shell boots and survives 60s".
param(
  [string]$Map = 'Maps\AllBuildingsAllSidesUnitTest_Save\AllBuildingsAllSidesUnitTest_Save.map',
  [int]$Seconds = 90,
  [string]$ModName = 'UkraineMod',
  [switch]$NoDraw,
  [string]$LogFile = 'C:\Users\libby\Default Project\mod\work\matchtest.log'
)
$ErrorActionPreference = 'Continue'
$g  = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$dumps = Join-Path $ud 'CrashDumps'

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

function SnapDumps { @(Get-ChildItem $dumps -Filter '*.dmp' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name }) }
$pre = SnapDumps

$argsList = @('-quickstart', '-mod', $ModName, '-map', $Map, '-noaudio', '-novideo', '-noshellmap')
if ($NoDraw) { $argsList += '-noDraw' }

"launching: Generals.exe $($argsList -join ' ')"
$proc = $null
try {
  $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $argsList -WorkingDirectory $g -PassThru -ErrorAction Stop
  "pid=$($proc.Id)"
} catch {
  "Start-Process failed: $($_.Exception.Message)"
}

$deadline = (Get-Date).AddSeconds($Seconds)
$alive = $true
$newDump = $null
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 750
  $p = Get-Process Generals -ErrorAction SilentlyContinue
  if (-not $p) { $alive = $false; break }
  $now = SnapDumps
  $added = @($now | Where-Object { $pre -notcontains $_ })
  if ($added.Count -gt 0) { $newDump = $added[0]; $alive = $true; break }
}

$post = SnapDumps
$addedAll = @($post | Where-Object { $pre -notcontains $_ })
if ($addedAll.Count -gt 0) { $newDump = $addedAll[0] }

$elapsed = [int]((Get-Date).TotalSeconds)
$result = [ordered]@{
  Launched = ($null -ne $proc)
  NewCrashDump = $newDump
  Crashed = ($null -ne $newDump)
  SurvivedFullWindow = ($alive -and $null -eq $newDump)
}

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1

$result.GetEnumerator() | ForEach-Object { '{0,-20} {1}' -f $_.Key, $_.Value } | Tee-Object -FilePath $LogFile
if ($newDump) {
  "`n--- analysing crash dump ---" | Tee-Object -Append -FilePath $LogFile
  $dmpPath = Join-Path $dumps $newDump
  powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\DumpFast.ps1' -Dmp $dmpPath 2>&1 |
    Tee-Object -Append -FilePath $LogFile
}
