# SmokeLock.ps1 - prove the kernel-mutex launch lock serializes game runs.
# Runs two fleet workers in parallel (T_P1 + S13, both known-good configs)
# and samples concurrent Generals process count every second.
# PASS criteria: max concurrent == 1, both tests PASS, no INVALID, no leftover.
param()
$ErrorActionPreference = 'Continue'
$w = (Get-Location).Path
$lockFile = Join-Path $w 'mod\work\bisect\results\LAUNCH_LOCK'
if (Test-Path $lockFile) { Remove-Item $lockFile -Force -ErrorAction SilentlyContinue; "removed stale LAUNCH_LOCK file" }
$g = @(Get-Process Generals -ErrorAction SilentlyContinue)
if ($g.Count -gt 0) { "ABORT: games already running: $($g -join ',')"; exit 1 }
$null = Add-Type -Namespace GC -Name MutexCanary -MemberDefinition @'
[DllImport("kernel32.dll", SetLastError=true)]
public static extern System.IntPtr OpenMutex(uint dwDesiredAccess, bool bInheritHandle, System.String lpName);
[DllImport("kernel32.dll", SetLastError=true)]
[return: MarshalAs(UnmanagedType.Bool)]
public static extern bool CloseHandle(System.IntPtr hObject);
'@ -PassThru
$h = [GC.MutexCanary]::OpenMutex(0x1F0000, $false, '685EAFF2-3216-4265-B047-251C5F4B82F3')
if ($h -ne [System.IntPtr]::Zero) { [void][GC.MutexCanary]::CloseHandle($h); "ABORT: game mutex held by someone"; exit 1 }
"env clear; launching two parallel workers"
$fw = Join-Path $w 'tools\FleetWorker.ps1'
$res = Join-Path $w 'mod\work\bisect\results'
# NOTE: single-string ArgumentList (array form joins without quoting -> breaks paths with spaces)
$argA = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -WorkerId W0 -Tests T_P1' -f $fw
$argB = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -WorkerId W0B -Tests S13' -f $fw
$a = Start-Process powershell -ArgumentList $argA -WorkingDirectory $w -PassThru -RedirectStandardOutput (Join-Path $res 'W0.out') -RedirectStandardError (Join-Path $res 'W0.err')
$b = Start-Process powershell -ArgumentList $argB -WorkingDirectory $w -PassThru -RedirectStandardOutput (Join-Path $res 'W0B.out') -RedirectStandardError (Join-Path $res 'W0B.err')
"workers: A(pid=$($a.Id)) T_P1   B(pid=$($b.Id)) S13"
$max = 0
$deadline = (Get-Date).AddMinutes(10)
while ((Get-Date) -lt $deadline) {
  $n = @(Get-Process Generals -ErrorAction SilentlyContinue).Count
  if ($n -gt $max) { $max = $n }
  $aDone = $a.HasExited
  $bDone = $b.HasExited
  if ($aDone -and $bDone) { break }
  Start-Sleep -Seconds 1
}
"max concurrent generals seen: $max"
"=== W0.log ==="; Get-Content (Join-Path $w 'mod\work\bisect\results\W0.log')
"=== W0B.log ==="; Get-Content (Join-Path $w 'mod\work\bisect\results\W0B.log')
"=== W0.err ==="; if (Test-Path (Join-Path $res 'W0.err')) { Get-Content (Join-Path $res 'W0.err') }
"=== W0B.err ==="; if (Test-Path (Join-Path $res 'W0B.err')) { Get-Content (Join-Path $res 'W0B.err') }
$left = @(Get-Process Generals -ErrorAction SilentlyContinue)
"leftover games: $($left.Count)"
if ($max -le 1) { "SMOKE RESULT: SERIALIZED OK" } else { "SMOKE RESULT: RACE DETECTED" }
