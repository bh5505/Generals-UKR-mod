# A12-Retry.ps1 - run a drive session until it produced the evidence named in -Need.
# WHY: this install's engine exits cleanly (ExitCode=0, no crash file) on a fraction of launches
# part-way through menu navigation. A single attempt therefore proves nothing about the mod; a
# retry loop that stops on a REAL capture does. Retries are reported, never hidden.
param(
  [Parameter(Mandatory=$true)][string]$StepsFile,
  [Parameter(Mandatory=$true)][string]$Need,
  [int]$MaxAttempts = 6
)
$ErrorActionPreference = 'Continue'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
$needPath = Join-Path $w ('mod\work\qa\captures\evidence\' + $Need + '.png')

for ($a = 1; $a -le $MaxAttempts; $a++) {
  "[retry] attempt $a/$MaxAttempts for '$Need'"
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 3
  Remove-Item (Join-Path $w 'mod\work\.gamelock') -Force -ErrorAction SilentlyContinue
  $started = Get-Date
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A12-DriveSession.ps1') -StepsFile $StepsFile *> (Join-Path $w 'mod\work\qa\a12-run.log')
  # A capture only counts if THIS attempt wrote it. Existence alone is not proof: an earlier
  # attempt (or an earlier session) may have left the file behind, which is exactly the kind of
  # stale artefact this project keeps getting burned by.
  if (Test-Path $needPath) {
    $mt = (Get-Item $needPath).LastWriteTime
    if ($mt -ge $started.AddSeconds(-2)) {
      "[retry] SUCCESS on attempt $a - $needPath written at $mt"
      Get-Content (Join-Path $w 'mod\work\qa\a12-run.log') | Select-Object -Last 14
      exit 0
    }
    "[retry] attempt $a did not rewrite $Need (file is from $mt, attempt started $started)"
  } else {
    "[retry] attempt $a produced no $Need"
  }
  Get-Content (Join-Path $w 'mod\work\qa\a12-run.log') | Select-Object -Last 4
  Start-Sleep -Seconds 2
}
"[retry] FAILED after $MaxAttempts attempts"
exit 1
