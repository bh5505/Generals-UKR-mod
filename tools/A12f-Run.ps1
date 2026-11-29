# A12f-Run.ps1 - launch + drive with retries, because this install self-exits during startup.
#
# The documented flake: the process dies at settle or shortly after the menu opens, ExitCode 0/-1,
# NO crash file (cycle-005 §7.2, measured 3/3 and 2/3 in different windows). It is not a mod fault
# and it does not correlate with content, so the only correct response is to relaunch and say so.
# Everything about the run that DID happen is kept: log lines are appended, not overwritten.
param(
  [Parameter(Mandatory=$true)][string]$StepsFile,
  [int]$Attempts = 6,
  [string]$Log = 'mod\work\qa\a12f-run.log',
  [int]$GapSeconds = 6
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
for ($a = 1; $a -le $Attempts; $a++) {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Seconds $GapSeconds
  Remove-Item (Join-Path $w 'mod\work\.gamelock') -Force -ErrorAction SilentlyContinue
  Write-Host ("===== A12f-Run attempt {0}/{1}  {2}" -f $a, $Attempts, (Get-Date -Format 'HH:mm:ss'))
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A19-Drive.ps1') `
           -Mod UkraineMod -XRes 800 -YRes 600 -StepsFile $StepsFile -Log $Log 2>&1
  $out | Select-Object -Last 6 | ForEach-Object { Write-Host $_ }
  $line = ($out | Where-Object { "$_" -match 'END alive=' } | Select-Object -Last 1)
  Write-Host ("  -> {0}" -f $line)
  if ("$line" -match 'END alive=True') { Write-Host 'RUN COMPLETED with the game still alive'; exit 0 }
  # Only a run that captured VALID match evidence is worth keeping. A death during the lobby, or a
  # death before waitmatch reported READY, is the documented launch flake and is retried.
  $gotMatch = ($out | Where-Object { "$_" -match 'waitmatch poll .*READY' -and "$_" -match '-> READY' } | Select-Object -First 1)
  $gotValid = ($out | Where-Object { "$_" -match 'RESULT: VALID' } | Select-Object -First 1)
  if ($gotMatch -and $gotValid) {
    Write-Host '  run reached a live match and captured VALID evidence - NOT retrying'
    exit 3
  }
  Write-Host '  died before a live match was proven - retrying (known environmental flake)'
}
Write-Host 'all attempts exhausted'
exit 1
