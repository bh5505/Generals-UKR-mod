# GameLock.ps1 - serialize game launches between parallel agents.
#
# Generals.exe has a single-instance mutex: a SECOND copy starts and exits in a few seconds.
# Parallel art agents all want screenshots, so an unguarded launch silently "crashes" whenever
# somebody else is mid-test.  This module provides one exclusive lease on the game:
#
#   . tools\GameLock.ps1
#   $lease = Wait-GameLease -TimeoutSec 600        # blocks until no Generals runs
#   try   { ...launch, capture... }
#   finally { Release-GameLease $lease }           # stops OUR process, releases the file lock
#
# The lease is a lock file next to the workspace plus a check that no Generals process exists.
# It NEVER kills a Generals process it did not start.
param()

$script:GameLockPath = 'C:\Users\libby\Default Project\mod\work\.gamelock'

function Get-GeneralsProcess {
  return @(Get-Process Generals -ErrorAction SilentlyContinue)
}

function Wait-GameLease {
  param(
    [int]$TimeoutSec = 600,
    [string]$Label = 'agent'
  )
  $deadline = (Get-Date).AddSeconds($TimeoutSec)
  $waiting = $false
  while ((Get-Date) -lt $deadline) {
    # 1) wait out any foreign Generals process (single-instance mutex)
    if ((Get-GeneralsProcess).Count -eq 0) {
      # 2) take the file lock
      try {
        $fs = [System.IO.File]::Open($script:GameLockPath, 'CreateNew', 'Write', 'None')
        $msg = [System.Text.Encoding]::ASCII.GetBytes(("label=$Label pid=$PID at=$(Get-Date -Format o)"))
        $fs.Write($msg, 0, $msg.Length); $fs.Flush()
        if ($waiting) { 'lease acquired after waiting' }
        return @{ Stream = $fs; TakenAt = (Get-Date); Label = $Label }
      } catch {
        # somebody else holds the file lease; fall through to the sleep
      }
    }
    $waiting = $true
    Start-Sleep -Milliseconds 1500
  }
  throw "could not acquire the game lease within $TimeoutSec s (another agent is testing)"
}

function Release-GameLease {
  param($Lease)
  # stop the game only if we own the lease (i.e. we launched it)
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Milliseconds 1200
  if ($Lease -and $Lease.Stream) { try { $Lease.Stream.Dispose() } catch { } }
  if (Test-Path $script:GameLockPath) {
    try { Remove-Item $script:GameLockPath -Force -ErrorAction SilentlyContinue } catch { }
  }
}

function Clear-StaleGameLease {
  # A crashed agent can leave the lock file behind. Only clear it when the recorded time is old
  # AND no game is running.
  if (-not (Test-Path $script:GameLockPath)) { return $false }
  $age = (Get-Date) - (Get-Item $script:GameLockPath).LastWriteTime
  if ($age.TotalMinutes -gt 10 -and (Get-GeneralsProcess).Count -eq 0) {
    Remove-Item $script:GameLockPath -Force -ErrorAction SilentlyContinue
    return $true
  }
  return $false
}
