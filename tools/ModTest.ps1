param(
  [Parameter(Mandatory=$true)][string]$Name,
  [string]$Include,     # ';'-separated file paths (relative to mod\uk); empty = use all
  [switch]$KeepGame     # don't kill a running Generals
)
$IncludeList = if ($Include) { $Include -split ';' } else { @() }
$ErrorActionPreference = 'Stop'
$w = (Get-Location).Path
$ov = Join-Path $w 'mod\uk'
$install = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod'
$game = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\Generals.exe'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'

# kill running game (leave one if -KeepGame)
if (-not $KeepGame) { Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force }

$crashBefore = if (Test-Path "$ud\ReleaseCrashInfo.txt") { (Get-Item "$ud\ReleaseCrashInfo.txt").LastWriteTime } else { [datetime]::MinValue }

# stage a copy of the mod dir with only the included files
$stage = Join-Path $env:TEMP "opencode\uktest-stage"
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Path $stage | Out-Null
if ($IncludeList.Count -eq 0) {
  Get-ChildItem $ov -Recurse -File | ForEach-Object {
    $rel = $_.FullName.Substring($ov.Length + 1)
    $dest = Join-Path $stage $rel
    $d = Split-Path $dest -Parent
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    Copy-Item $_.FullName $dest
  }
} else {
  foreach ($i in $IncludeList) {
    $rel = $i.Trim()
    $src = Join-Path $ov $rel
    if (-not (Test-Path $src)) { Write-Error "include missing: $rel"; exit 1 }
    $dest = Join-Path $stage $rel
    $d = Split-Path $dest -Parent
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Path $d -Force | Out-Null }
    Copy-Item $src $dest
  }
}

$big = Join-Path $env:TEMP "opencode\uktest-$Name.big"
if (Test-Path $big) { Remove-Item $big -Force }
& (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $stage | Out-Null
Copy-Item $big "$install\UkraineMod.big" -Force

# launch
Start-Process -FilePath $game -ArgumentList '-mod UkraineMod' -WorkingDirectory (Split-Path $game) -ErrorAction SilentlyContinue
Start-Sleep -Seconds 35
$alive = (Get-Process Generals -ErrorAction SilentlyContinue) -ne $null
$crashed = (Test-Path "$ud\ReleaseCrashInfo.txt") -and ((Get-Item "$ud\ReleaseCrashInfo.txt").LastWriteTime -gt $crashBefore)
$crashMsg = if ($crashed) { (Get-Content "$ud\ReleaseCrashInfo.txt" | Select-Object -Skip 1 -First 1) } else { '' }
"RESULT[$Name]: alive=$alive crashed=$crashed crashMsg='$crashMsg'"
if (-not $alive -and -not $crashed) { "  (process gone, no new crash file)" }
