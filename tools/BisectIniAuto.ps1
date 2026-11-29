# BisectIniAuto.ps1 - find the INI file(s) that crash the mod, unattended.
#
# METHOD (chosen because blanking one file out of a cross-referencing set produces a DIFFERENT crash
# that masks the first): DELETE a group of whole files. If the mod then boots, the cause is inside the
# group that was deleted. That is a valid decision procedure even with cross-references, because
# deleting a file the engine never needed cannot mask anything else.
#
# The crash signal is deliberately conservative: the mod is CRASHED if either the process exits, or a
# ReleaseCrashInfo.txt appears. Both were observed a few seconds in, so a 25 s settle is plenty.
param(
  [string]$Source = 'C:\Users\libby\Default Project\mod\uk',
  [string]$Log    = 'C:\Users\libby\Default Project\mod\work\bisect-ini.log',
  [int]$SettleSec = 25
)
$ErrorActionPreference = 'Stop'
$w  = 'C:\Users\libby\Default Project'
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$modDir = Join-Path $ud 'UkraineMod'
$g  = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour'
$work = Join-Path $w 'mod\work\bi'
$big  = Join-Path $w 'mod\work\bi.big'
$crashFile = Join-Path $ud 'ReleaseCrashInfo.txt'

function Log([string]$m) { Add-Content -Path $Log -Value $m -Encoding UTF8; Write-Host $m }

function Test-Set([string[]]$exclude, [string]$label) {
  if (Test-Path $work) { Remove-Item $work -Recurse -Force }
  Copy-Item $Source $work -Recurse -Force
  foreach ($rel in $exclude) { $p = Join-Path $work $rel; if (Test-Path $p) { Remove-Item $p -Force } }
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $work | Out-Null

  $backup = Join-Path $w 'mod\work\bi-installed.big'
  if (-not (Test-Path $backup)) { Copy-Item (Join-Path $modDir 'UkraineMod.big') $backup -Force }
  Copy-Item $big (Join-Path $modDir 'UkraineMod.big') -Force

  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 3
  Remove-Item $crashFile -Force -ErrorAction SilentlyContinue
  $p = Start-Process -FilePath (Join-Path $g 'Generals.exe') -ArgumentList '-mod','UkraineMod' -WorkingDirectory $g -PassThru
  $crashed = $false
  $steps = [Math]::Ceiling($SettleSec / 3)
  for ($i = 0; $i -lt $steps; $i++) {
    Start-Sleep -Seconds 3
    if (Test-Path $crashFile) { $crashed = $true; break }
    if ($p.HasExited) { $crashed = $true; break }
  }
  Get-Process Generals -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Copy-Item $backup (Join-Path $modDir 'UkraineMod.big') -Force
  Log ("{0,-46} -> {1}" -f $label, $(if ($crashed) { 'CRASHED' } else { 'BOOTED' }))
  return $crashed
}

"" | Set-Content $Log
Log '=== BisectIniAuto ==='
$cands = @(Get-ChildItem (Join-Path $Source 'Data\INI') -Recurse -Filter '*.ini' |
  ForEach-Object { $_.FullName.Substring((Resolve-Path $Source).Path.Length + 1) } | Sort-Object)
Log ("candidates: {0}" -f $cands.Count)
foreach ($c in $cands) { Log ('   + ' + $c) }

if (-not (Test-Set @() 'CONTROL: nothing removed')) {
  Log 'CONTROL did not crash -> cannot bisect. Restore and retest.'; exit 0
}

$remaining = $cands
$round = 0
while ($remaining.Count -gt 1) {
  $round++
  $half = [Math]::Floor($remaining.Count / 2)
  $first  = @($remaining[0..($half - 1)])
  $second = @($remaining[$half..($remaining.Count - 1)])
  Log ("--- round {0}: {1} remain, deleting {2} of them" -f $round, $remaining.Count, $first.Count)
  if (Test-Set $first ('delete: ' + (($first | ForEach-Object { Split-Path $_ -Leaf }) -join ' '))) {
    Log ("    still crashes -> cause is in the {0} files KEPT" -f $second.Count)
    $remaining = $second
  } else {
    Log ("    boots -> cause is in the {0} files DELETED" -f $first.Count)
    $remaining = $first
  }
}
Log ("RESULT: crashing file = {0}" -f ($remaining -join ', '))

if (Test-Path $work) { Remove-Item $work -Recurse -Force }
Remove-Item $big -Force -ErrorAction SilentlyContinue
