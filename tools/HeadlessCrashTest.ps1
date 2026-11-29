param()
$ErrorActionPreference = 'Continue'
$g = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$crash = Join-Path $ud 'ReleaseCrashInfo.txt'

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 2

$pre = $null
if (Test-Path $crash) { $pre = (Get-Item $crash).LastWriteTime }
Write-Output "crash file before: $($pre)"

# launch with retries (Start-Process is flaky: 'canceled by the user' when the child dies within ~1s)
$proc = $null
$launched = $false
for ($attempt = 1; $attempt -le 4; $attempt++) {
  try {
    $proc = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList '-headless','-mod','UkraineMod' -WorkingDirectory $g -PassThru -ErrorAction Stop
    Write-Output "attempt ${attempt}: Start-Process OK id=$($proc.Id)"
  } catch {
    Write-Output "attempt ${attempt}: Start-Process error: $($_.Exception.Message)"
  }
  # observe for up to 8s to see if the process actually ran
  $observed = $false
  for ($i = 0; $i -lt 40; $i++) {
    Start-Sleep -Milliseconds 200
    $p = Get-Process Generals -ErrorAction SilentlyContinue
    if ($p) { $observed = $true; break }
    if ((Test-Path $crash) -and ((-not $pre) -or ((Get-Item $crash).LastWriteTime -gt $pre))) { break }
  }
  if ($observed) { $launched = $true; Write-Output "attempt ${attempt}: process observed"; break }
  if ((Test-Path $crash) -and ((-not $pre) -or ((Get-Item $crash).LastWriteTime -gt $pre))) { $launched = $true; Write-Output "attempt ${attempt}: crash file appeared (process too fast to observe)"; break }
  Write-Output "attempt ${attempt}: nothing observed, retrying"
  Start-Sleep -Seconds 3
}

# wait for crash or exit
$crashed = $false
$aliveEnd = $false
$exitCode = $null
$deadline = (Get-Date).AddSeconds(60)
while ((Get-Date) -lt $deadline) {
  if ((Test-Path $crash) -and ((-not $pre) -or ((Get-Item $crash).LastWriteTime -gt $pre))) { $crashed = $true; break }
  $p3 = Get-Process Generals -ErrorAction SilentlyContinue
  if (-not $p3) { $aliveEnd = $false; break }
  $aliveEnd = $true
  Start-Sleep -Milliseconds 500
}
if (-not $crashed -and (Test-Path $crash)) {
  $now = (Get-Item $crash).LastWriteTime
  if ((-not $pre) -or ($now -gt $pre)) { $crashed = $true }
}
if ($aliveEnd) {
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
  $aliveEnd = $null -ne (Get-Process Generals -ErrorAction SilentlyContinue)
}
if ($proc -and -not $proc.HasExited) {
  try { $proc.WaitForExit(10000) | Out-Null; $exitCode = $proc.ExitCode } catch {}
}

Write-Output "RESULT: launched=$launched crashed=$crashed aliveAtEnd=$aliveEnd exitCode=$exitCode"
if ($crashed -and (Test-Path $crash)) {
  $first = (Get-Content $crash -TotalCount 2)
  Write-Output "crash: $($first -join ' | ')"
}

