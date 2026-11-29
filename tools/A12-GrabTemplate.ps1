# A12-GrabTemplate.ps1 - capture the skirmish lobby with a specific PlayerTemplate preset,
# retrying until the frame is really the LOBBY (not the Credits screen the flaky menu click
# sometimes lands on).
param([Parameter(Mandatory=$true)][int]$Template, [int]$MaxAttempts = 5)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$shot = "A12-tpl$Template"
$path = Join-Path $w "mod\work\shots\a12\$shot.png"
$log = Join-Path $w "mod\work\qa\a12-run-t$Template.log"

for ($a = 1; $a -le $MaxAttempts; $a++) {
  Remove-Item (Join-Path $w 'mod\work\.gamelock') -Force -ErrorAction SilentlyContinue
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 4
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A12-DriveSession.ps1') -StepsFile (Join-Path $w "mod\work\qa\a12-steps-t$Template.txt") *> $log
  if (-not (Test-Path $path)) { "t$Template attempt $a : no shot"; continue }
  if ((Get-Item $path).LastWriteTime -lt (Get-Date).AddMinutes(-2)) { "t$Template attempt $a : stale shot"; continue }
  # lobby check: the right-hand column of the SKIRMISH panel is neutral grey (~56,55,57).
  # The CREDITS screen is ~51,39,59 (purple). Use the measured discriminator.
  $mm = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A12-MenuMap.ps1') -Path $path 2>&1
  $rc = ($mm | Select-String 'rightcol').Line
  "t$Template attempt $a : $rc"
  if ($rc -match 'rightcol\s*:\s*(\d+),(\d+),(\d+)') {
    $r = [int]$Matches[1]; $g = [int]$Matches[2]; $b = [int]$Matches[3]
    # lobby: r,g,b close together and moderately bright; credits: blue far above red
    if (([Math]::Abs($r - $g) -lt 10) -and ($b - $r -lt 10)) { "t$Template LOBBY confirmed on attempt $a"; exit 0 }
  }
  if ($rc -match 'colours\s*:\s*(\d+)') {
    # the lobby panel is ~4.4k colours; a credits/purple frame is ~4.4k too, so fall through to
    # the rightcol test only. Log it for the audit trail.
    "t$Template attempt $a : colours=$($Matches[1]) (not lobby)"
  }
}
"t$Template FAILED after $MaxAttempts attempts"
exit 1
