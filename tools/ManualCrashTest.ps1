# ManualCrashTest.ps1 - build a bisect pack, run it headless ONCE, keep the dumps.
# Usage: ManualCrashTest.ps1 -TestId X2 -Blocks "106" [-TimeoutSec 120]
param(
  [Parameter(Mandatory=$true)][string]$TestId,
  [Parameter(Mandatory=$true)][string]$Blocks,
  [int]$TimeoutSec = 120
)
$w = 'C:\Users\libby\Default Project'
$game = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$exe = Join-Path $game 'Generals.exe'
$ud = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data'
$blkDir = Join-Path $w 'mod\work\bisect\blocks'

if (@(Get-Process Generals -ErrorAction SilentlyContinue).Count -gt 0) { throw "a Generals process is already running - aborting" }

# 1. build tree + object file
$tree = Join-Path $w ("mod\work\bisect\gen\MT_" + $TestId)
if (Test-Path $tree) { Remove-Item $tree -Recurse -Force }
robocopy (Join-Path $w 'mod\uk') $tree /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
$obj = @('; manual test ' + $TestId + ' blocks: ' + $Blocks)
foreach ($part in ($Blocks -split ',')) {
  $n = [int]$part.Trim()
  $f = Get-ChildItem $blkDir -Filter ("blk{0:D3}_*.ini" -f $n) | Select-Object -First 1
  if (-not $f) { throw "block $n not found" }
  $obj += @((Get-Content $f.FullName -Raw) -split "`r`n")
  $obj += ''
}
$obj | Set-Content (Join-Path $tree 'Data\INI\Object\UkraineFaction.ini') -Encoding ASCII

# 2. pack
$big = Join-Path $w ("mod\dist\test\MT_" + $TestId + ".big")
if (Test-Path $big) { Remove-Item $big -Force }
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $tree | Out-Null
if (-not (Test-Path $big)) { throw "pack failed" }

# 3. install
$modDir = Join-Path $ud ('F_MT_' + $TestId)
if (Test-Path $modDir) { Remove-Item $modDir -Recurse -Force }
New-Item -ItemType Directory -Path $modDir -Force | Out-Null
Copy-Item $big (Join-Path $modDir ('F_MT_' + $TestId + '.big')) -Force

# 4. clean previous crash artifacts so we can attribute fresh ones
$cf = Join-Path $ud 'ReleaseCrashInfo.txt'
if (Test-Path $cf) { Remove-Item $cf -Force }
$cfPrev = Join-Path $ud 'ReleaseCrashInfoPrev.txt'
if (Test-Path $cfPrev) { Remove-Item $cfPrev -Force }
$dumps = Join-Path $ud 'CrashDumps'
if (Test-Path $dumps) { Get-ChildItem $dumps -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }

# 5. launch and wait
$launchTime = Get-Date
"LAUNCHED at $launchTime"
$proc = Start-Process -FilePath $exe -ArgumentList ('-headless -mod F_MT_' + $TestId) -WorkingDirectory $game -PassThru
$deadline = (Get-Date).AddSeconds($TimeoutSec)
while ((Get-Date) -lt $deadline -and -not $proc.HasExited) { Start-Sleep -Milliseconds 300 }
$runSec = 0
$exitCode = $null
if ($proc.HasExited) {
  $runSec = [Math]::Round(((Get-Date) - $launchTime).TotalSeconds)
  $exitCode = $proc.ExitCode
} else {
  "STILL ALIVE at timeout - killing"
  Stop-Process -Id $proc.Id -Force
  $runSec = [Math]::Round(((Get-Date) - $launchTime).TotalSeconds)
}
"RESULT exited=$($proc.HasExited) exit=$exitCode runSec=$runSec"

# 6. report crash artifacts
"=== dumps ==="
if (Test-Path $dumps) {
  $d = Get-ChildItem $dumps -ErrorAction SilentlyContinue
  if ($d) { $d | ForEach-Object { "{0,12}  {1}" -f $_.Length, $_.Name } } else { "(none)" }
} else { "(CrashDumps dir absent)" }
"=== ReleaseCrashInfo.txt ==="
if (Test-Path $cf) { Get-Content $cf -Raw } else { "(absent)" }
"=== ReleaseCrashInfoPrev.txt ==="
if (Test-Path $cfPrev) { Get-Content $cfPrev -Raw } else { "(absent)" }

# 7. leave artifacts in place (dumps + mod dir) for analysis
"ARTIFACTS KEPT: $modDir , $dumps"
