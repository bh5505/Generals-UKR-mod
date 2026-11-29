# LaunchShot2.ps1 - launch the mod into a match, poll (not sleep) until the game window exists,
# then park + screenshot. Captures early because the AllBuildings test map ends the match by
# itself after ~35 s and the process returns to the shell / exits.
param(
  [string]$Map = 'Maps\AllBuildingsAllSidesUnitTest_Save\AllBuildingsAllSidesUnitTest_Save.map',
  [string]$ModName = 'UkraineMod',
  [int]$MaxWaitSec = 40,
  [int]$SettleMs = 2500,
  [string]$Shot = 'shot.png',
  [string]$Keys = '',
  [string]$ClientClick = '',
  [switch]$KeepRunning
)
$ErrorActionPreference = 'Continue'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$a = @('-quickstart', '-mod', $ModName, '-map', $Map, '-noaudio', '-novideo', '-noshellmap')
'launching: Generals.exe ' + ($a -join ' ')
$p = $null
try { $p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru }
catch { "launch failed: $($_.Exception.Message)"; exit 1 }
"pid=$($p.Id)"

# poll for a real window (the process exists immediately but the window appears later)
$deadline = (Get-Date).AddSeconds($MaxWaitSec)
$hwnd = 0
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 500
  $q = Get-Process Generals -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1
  if ($q) { $hwnd = $q.MainWindowHandle; break }
}
if ($hwnd -eq 0) { 'NO GAME WINDOW within ' + $MaxWaitSec + 's'; Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; exit 1 }
"window up after polling"

Start-Sleep -Milliseconds $SettleMs

$g2 = Join-Path $w 'tools\G2.ps1'
if ($Keys -or $ClientClick) {
  $extra = @('-Park')
  if ($Keys) { $extra += '-Keys'; $extra += $Keys }
  if ($ClientClick) { $extra += '-ClientClick'; $extra += $ClientClick }
  $extra += '-Wait'; $extra += '1200'
  $extra += '-Shot'; $extra += $Shot
  & powershell -NoProfile -ExecutionPolicy Bypass -File $g2 @extra
} else {
  & powershell -NoProfile -ExecutionPolicy Bypass -File $g2 -Park -Wait 1200 -Shot $Shot
}

if (-not $KeepRunning) {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  'game stopped'
} else { 'game left running' }
