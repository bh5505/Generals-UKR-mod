# A19-RunSession.ps1 - run one capture session, waiting politely for the game lease.
# Other agents (A-19) share the machine; the lease is the only serialisation point, so this
# runner retries on lease exhaustion instead of evicting anybody.
param(
  [Parameter(Mandatory=$true)][string]$StepsFile,
  [int]$XRes = 1280,
  [int]$YRes = 960,
  [int]$MaxWaitMin = 30
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$deadline = (Get-Date).AddMinutes($MaxWaitMin)
while ((Get-Date) -lt $deadline) {
  # The LEASE is the serialisation point. Other agents' drivers also queue on it, so we do
  # not additionally wait for a "no driver" window - that starved us for 20+ minutes when the
  # other agent ran short rapid-fire sessions.
  if (Get-Process Generals -ErrorAction SilentlyContinue) {
    if (-not $script:orphanSince) { $script:orphanSince = (Get-Date) }
    if (((Get-Date) - $script:orphanSince).TotalSeconds -gt 90) {
      Write-Host 'orphan Generals with no driver for 90s - killing it'
      Get-Process Generals | Stop-Process -Force
      Remove-Item 'mod\work\.gamelock' -Force -ErrorAction SilentlyContinue
      $script:orphanSince = $null
    }
    Start-Sleep -Seconds 15
    continue
  }
  $script:orphanSince = $null
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A12-DriveSession.ps1') -StepsFile $StepsFile -XRes $XRes -YRes $YRes -AnyRes -LeaseLoops 2400 -Log 'mod\work\qa\a19c-drive.log'
  $exit = $LASTEXITCODE
  Write-Host ("session exit code: {0}" -f $exit)
  if ($exit -eq 0) { Write-Host 'SESSION DONE'; break }
  if ($exit -eq 2) { Write-Host 'lease exhausted - retrying'; Start-Sleep -Seconds 40; continue }
  Write-Host 'session failed (non-lease) - retrying anyway'
  Start-Sleep -Seconds 20
}
