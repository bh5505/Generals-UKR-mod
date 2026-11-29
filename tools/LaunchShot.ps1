# LaunchShot.ps1 - launch the mod into a real match, wait, then park the window and screenshot it.
# Unlike MatchTest (which kills the game and judges only survival), this leaves the game running
# long enough to capture geometry. Kill afterwards with: Get-Process Generals | Stop-Process -Force
param(
  [string]$Map = 'Maps\AllBuildingsAllSidesUnitTest_Save\AllBuildingsAllSidesUnitTest_Save.map',
  [string]$ModName = 'UkraineMod',
  [int]$WarmupSec = 45,
  [string]$Shot = 'shot.png',
  [switch]$KeepRunning
)
$ErrorActionPreference = 'Continue'
$g  = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w  = 'C:\Users\libby\Default Project'

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$a = @('-quickstart', '-mod', $ModName, '-map', $Map, '-noaudio', '-novideo', '-noshellmap')
'launching: Generals.exe ' + ($a -join ' ')
try {
  $p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
  "pid=$($p.Id)"
} catch { "launch failed: $($_.Exception.Message)"; exit 1 }

Start-Sleep -Seconds $WarmupSec
$alive = Get-Process Generals -ErrorAction SilentlyContinue
if (-not $alive) { 'GAME EXITED before capture'; exit 1 }

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\G2.ps1') -Park -Shot $Shot
if (-not $KeepRunning) {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  'game stopped'
} else { 'game left running' }
