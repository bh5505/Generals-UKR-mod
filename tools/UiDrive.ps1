# UiDrive.ps1 - launch the mod into the shell (no -quickstart), skip the intros, then perform a
# scripted sequence of design-space clicks/keys with a screenshot after each step.
# Design space is 800x600 (the game's .wnd coordinate system); G2 parks the window on-screen
# and scales clicks to the real client rect, so coordinates here are readable and stable.
#
# Usage:
#   UiDrive.ps1 -Steps "esc,esc,esc,click:644,294,shot:u1.png,wait:5000,shot:u2.png"
#   -keep      leave the game running at the end (default: stop it)
param(
  [string]$ModName = 'UkraineMod',
  [int]$Boot = 26,
  [string]$Steps = '',
  [switch]$Keep,
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\shots'
)
$ErrorActionPreference = 'Continue'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$w = 'C:\Users\libby\Default Project'
New-Item -ItemType Directory -Force $OutDir | Out-Null

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$a = @('-mod', $ModName, '-noaudio', '-novideo', '-noshellmap')
'launching: Generals.exe ' + ($a -join ' ')
$p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList $a -WorkingDirectory $g -PassThru
"pid=$($p.Id)"
Start-Sleep -Seconds $Boot
if (-not (Get-Process Generals -ErrorAction SilentlyContinue)) { 'GAME EXITED during boot'; exit 1 }

# park the window at a known size so design->screen scaling is deterministic
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\G2.ps1') -Park | Out-Null

$keys = @()
$clicks = @()
foreach ($s in ($Steps -split ',')) { }
# Steps are separated by ';' so , can stay the coordinate separator
foreach ($step in ($Steps -split ';')) {
  $step = $step.Trim()
  if (-not $step) { continue }
  $parts = $step -split ':'
  $verb = $parts[0].Trim().ToLower()
  switch ($verb) {
    'key' {
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\G2.ps1') -Keys $parts[1] | Out-Null
      Start-Sleep -Milliseconds 900
    }
    'click' {
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\G2.ps1') -ClientClick $parts[1] | Out-Null
      "click $($parts[1])"
    }
    'wait' {
      Start-Sleep -Milliseconds ([int]$parts[1])
    }
    'shot' {
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\G2.ps1') -Wait 900 -Shot $parts[1] | Out-Null
      "shot $($parts[1])"
    }
  }
}

if (-not $Keep) {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  'game stopped'
} else { 'game left running' }
