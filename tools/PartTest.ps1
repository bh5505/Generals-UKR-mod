param(
  [Parameter(Mandatory=$true)][string]$Name,
  [Parameter(Mandatory=$true)][string]$SrcFile,
  [string]$BigPath = 'Data\INI\Object\testpart.ini',
  [int]$WaitSec = 45
)
$ErrorActionPreference = 'Stop'
$w = (Get-Location).Path
$install = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod'
$game = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\Generals.exe'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'

Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 3
$crashBefore = if (Test-Path "$ud\ReleaseCrashInfo.txt") { (Get-Item "$ud\ReleaseCrashInfo.txt").LastWriteTime } else { [datetime]::MinValue }

$stage = Join-Path $env:TEMP "opencode\ukstage-$Name"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$dest = Join-Path $stage $BigPath
New-Item -ItemType Directory -Path (Split-Path $dest -Parent) -Force | Out-Null
Copy-Item $SrcFile $dest

$big = Join-Path $env:TEMP "opencode\uktest-$Name.big"
if (Test-Path $big) { Remove-Item $big -Force }
& (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $stage | Out-Null
Copy-Item $big "$install\UkraineMod.big" -Force

$started = $false
try {
  $p = Start-Process -FilePath $game -ArgumentList '-headless','-mod','UkraineMod' -WorkingDirectory (Split-Path $game) -PassThru -WindowStyle Hidden -ErrorAction Stop
  $started = $true
} catch {
  "Start-Process failed: $($_.Exception.Message)"
  try {
    $p = Start-Process -FilePath 'cmd' -ArgumentList '/c', (Split-Path $game), (Split-Path $game -Leaf), '-headless','-mod','UkraineMod' -PassThru -WindowStyle Hidden -ErrorAction Stop
    $started = $true
  } catch { "cmd fallback failed: $($_.Exception.Message)" }
}

$deadline = (Get-Date).AddSeconds($WaitSec)
$alive = $true
while ((Get-Date) -lt $deadline) {
  Start-Sleep -Seconds 3
  if ($started) {
    $r = $p | Get-Process -ErrorAction SilentlyContinue
    if ($r -eq $null) { $alive = $false; break }
  } else {
    if ((Get-Process Generals -ErrorAction SilentlyContinue) -eq $null) { $alive = $false; break }
  }
}
if ($alive) { Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force }
$crashed = (Test-Path "$ud\ReleaseCrashInfo.txt") -and ((Get-Item "$ud\ReleaseCrashInfo.txt").LastWriteTime -gt $crashBefore)
$crashMsg = if ($crashed) { (Get-Content "$ud\ReleaseCrashInfo.txt" | Select-Object -Skip 1 -First 1) } else { '' }
"RESULT[$Name]: started=$started survivedInit=$alive crashed=$crashed crashMsg='$crashMsg'"
