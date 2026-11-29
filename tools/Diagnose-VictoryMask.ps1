# Diagnose-VictoryMask.ps1
# Decisive: which victory condition does the engine actually test?
# VictoryConditions::hasSinglePlayerBeenDefeated branches on ISSET(NOUNITS)/ISSET(NOBUILDINGS).
# If the default condition includes NOUNITS, a player whose STARTING UNIT fails to spawn is
# defeated on frame 1 -> the other side instantly "wins".
# So: (a) what is ISSET, (b) what are the defaults, (c) does the starting worker's model exist?
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$src = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc'

'=== 1. the ISSET macro (GeneralsMD VictoryConditions.cpp) ==='
$vc = Join-Path $src 'GeneralsMD\Code\GameEngine\Source\GameLogic\ScriptEngine\VictoryConditions.cpp'
$l = [System.IO.File]::ReadAllLines($vc)
for ($i=0; $i -lt 60; $i++) {
  if ($l[$i] -match '#define\s+ISSET' -or $l[$i] -match 'ISSET\(' -or $l[$i] -match 'm_victoryConditions') { 'L'+($i+1)+': '+$l[$i].Trim() }
}

''
'=== 2. what sets m_victoryConditions at runtime? ==='
for ($i=0; $i -lt $l.Count; $i++) {
  if ($l[$i] -match 'm_victoryConditions\s*=') { 'L'+($i+1)+': '+$l[$i].Trim() }
}

''
'=== 3. VICTORY_NOUNITS / NOBUILDINGS definitions ==='
Get-ChildItem $src -Recurse -Include '*.h' -ErrorAction SilentlyContinue | ForEach-Object {
  $h = Select-String -Path $_.FullName -Pattern 'VICTORY_NOUNITS|VICTORY_NOBUILDINGS' -ErrorAction SilentlyContinue | Select-Object -First 4
  if ($h) { $h | ForEach-Object { '   ' + ($_.Path -replace [regex]::Escape($src+'\'),'') + ':' + $_.LineNumber + '  ' + $_.Line.Trim() } }
} | Select-Object -First 8

''
'=== 4. the starting worker: does its Draw model exist? ==='
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'
$w3d = @{}
foreach ($f in (Get-ChildItem (Join-Path $root 'mod\uk\Art\W3D') -Filter '*.w3d' -ErrorAction SilentlyContinue)) { $w3d[$f.BaseName.ToUpper()] = 1 }
foreach ($fn in @('Ukr-039_Ukr_GLAInfantryWorker.ini','Ukr-040_Ukr_Zel_GLAInfantryWorker.ini','Ukr-041_Ukr_Hrom_GLAInfantryWorker.ini','Ukr-042_Ukr_Melnik_GLAInfantryWorker.ini')) {
  $p = Join-Path $objDir $fn
  if (-not (Test-Path $p)) { '   MISSING: ' + $fn; continue }
  $t = [System.IO.File]::ReadAllText($p)
  $name = [regex]::Match($t, '(?m)^Object\s+(\S+)').Groups[1].Value
  $models = [regex]::Matches($t, '(?m)^\s*Model\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
  $bad = @()
  foreach ($m in $models) {
    if ($m -eq 'NONE' -or $m -eq 'None') { continue }
    if (-not $w3d.ContainsKey($m.ToUpper())) { $bad += $m }
  }
  '   {0,-34} models={1,2}  missing={2}' -f $name, $models.Count, $(if ($bad.Count -eq 0) { 'none' } else { $bad -join ',' })
  if ($bad.Count -gt 0) { $bad | ForEach-Object { '        *** NOT IN OVERLAY: ' + $_ } }
}
