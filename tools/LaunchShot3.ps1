# LaunchShot3.ps1 - launch a Ukraine skirmish (Skirmish.ini preset), raise the game window
# immediately before EVERY capture, and optionally scroll the camera with the arrow keys so a
# large base can be inspected in pieces.  Focus theft by other windows is the failure mode this
# solves: CopyFromScreen grabs the desktop, so the game must be foreground at capture time.
param(
  [string]$ModName = 'UkraineMod',
  [int]$WarmupSec = 42,
  [string]$Shot = 'shot.png',
  [string]$Scroll = '',              # e.g. "left,left,up" (arrow-key pans before capture)
  [int]$BetweenShots = 900,
  [switch]$KeepRunning
)
$ErrorActionPreference = 'Continue'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3

# -quickstart with no -map uses Skirmish.ini (maps\alpine assault, PlayerTemplate = Ukraine)
$a = @('-quickstart', '-mod', $ModName, '-noaudio', '-novideo', '-noshellmap')
'launching: Generals.exe ' + ($a -join ' ')
$p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
"pid=$($p.Id)"

$deadline = (Get-Date).AddSeconds($WarmupSec)
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Milliseconds 700
  if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { 'GAME EXITED during warmup'; exit 1 }
}

$g2 = Join-Path $w 'tools\G2.ps1'
if ($Scroll) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File $g2 -Park -Keys $Scroll -Wait $BetweenShots -Shot $Shot
} else {
  & powershell -NoProfile -ExecutionPolicy Bypass -File $g2 -Park -Wait $BetweenShots -Shot $Shot
}

if (-not $KeepRunning) {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  'game stopped'
} else { 'game left running' }
