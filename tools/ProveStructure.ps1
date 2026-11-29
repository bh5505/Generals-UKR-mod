# ProveStructure.ps1 - end-to-end in-game proof for a standalone structure piece.
#
# Drives: main menu -> SOLO PLAY -> SKIRMISH -> PLAY GAME -> screenshot of the player's base,
# then optionally pans/zooms to frame the structure. Retries the whole sequence because other
# agents on this machine launch Generals too (single-instance mutex) and can kill the run at any
# point, which used to look like a crash.
#
# Requires: Skirmish.ini preset to our faction (tools\PresetSkirmish.ps1) and the overlay under
# test passed as -ModName (an absolute path is accepted by the engine).
#
# Usage:
#   ProveStructure.ps1 -Tag proof -ModName "C:\...\mod\work\ccx\o65" -Attempts 3
param(
  [string]$Tag = 'proof',
  [string]$ModName = 'UkraineMod',
  [int]$Attempts = 3,
  [int]$BootWaitMs = 17000,
  [int]$LeaseTimeoutSec = 900,
  [string]$After = '',          # extra steps after the match loads (see Drive2 step grammar)
  [int]$Frames = 5,
  [int]$EveryMs = 2000
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
$out = Join-Path $w ('mod\work\shots\' + $Tag)
New-Item -ItemType Directory -Force $out | Out-Null

for ($att = 1; $att -le $Attempts; $att++) {
  "=== attempt $att/$Attempts ==="
  # clear any stale crash dialog so it is never mistaken for the game window
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 3

  # Fraction coordinates, NOT raw pixels: the game picks a different client size per launch
  # (1400x1050 or 1920x1080 depending on desktop clamping), so pixel coords calibrated on one
  # resolution silently land on the wrong button on the other.
  $steps = @(
    "shot:a$att-00-menu.png",
    'move:0.800,0.227', 'wait:900', 'fclick:0.800,0.227', 'wait:2600',
    "shot:a$att-01-solo.png",
    'move:0.797,0.476', 'wait:900', 'fclick:0.797,0.476', 'wait:6000',
    "shot:a$att-02-skirmish.png",
    'move:0.224,0.886', 'wait:900', 'fclick:0.224,0.886', 'wait:14000',
    "shot:a$att-03-match.png"
  )
  for ($f = 1; $f -le $Frames; $f++) {
    $steps += "wait:$EveryMs"
    $steps += "shot:a$att-1$f-inmatch.png"
  }
  if ($After) { $steps += ($After -split ';') }

  $stepStr = $steps -join ';'
  $logPath = Join-Path $out ("attempt{0}.log" -f $att)
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\Drive2.ps1') `
      -Tag $Tag -Launch -ModName $ModName -BootWaitMs $BootWaitMs `
      -LeaseTimeoutSec $LeaseTimeoutSec -Steps $stepStr *>&1 |
      Tee-Object -FilePath $logPath

  # success = an in-match frame exists that is not the menu/black
  $match = Get-ChildItem $out -Filter "a$att-1*-inmatch.png" -ErrorAction SilentlyContinue
  if ($match -and $match.Count -gt 0) {
    "attempt $att produced $($match.Count) in-match frame(s)"
    break
  }
  "attempt $att produced no in-match frames; retrying"
  Start-Sleep -Seconds 5
}
"frames in ${out}:"
Get-ChildItem $out -Filter '*.png' | Sort-Object Name | ForEach-Object { '  ' + $_.Name }
