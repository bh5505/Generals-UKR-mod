# Diagnose-FlagModel.ps1
# The three general Command Posts (Zel/Hrom/Melnik) all reference a Draw model 'OCFlagGLA'
# that is NOT in our overlay. If it does not exist in retail either, the W3DModelDraw module
# fails, TheThingFactory::newObject() returns null, GameLogic::placeNetworkBuildingsForPlayer
# returns early, the player owns ZERO objects, and VictoryConditions declares them defeated on
# frame 1 -> the other side instantly "wins".
# This is the difference between the base faction CC (which uses UKROC_FLAG, in our overlay)
# and the three general CCs (which use OCFlagGLA, not in our overlay).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

'=== 1. every Model reference in the 4 Command Centers, and where it resolves ==='
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'
$overlay = @{}
foreach ($f in (Get-ChildItem (Join-Path $root 'mod\uk\Art\W3D') -Filter '*.w3d' -ErrorAction SilentlyContinue)) { $overlay[$f.BaseName.ToUpper()] = 1 }

# retail W3D names come from the retail .big; list what the retail extraction knows about
$retailW3D = @{}
foreach ($dir in @('mod\work\inizzh\Art\W3D','mod\work\maptest\Art\W3D')) {
  $p = Join-Path $root $dir
  if (Test-Path $p) { foreach ($f in (Get-ChildItem $p -Filter '*.w3d' -ErrorAction SilentlyContinue)) { $retailW3D[$f.BaseName.ToUpper()] = 1 } }
}
'   overlay W3D: ' + $overlay.Count + '   retail W3D known: ' + $retailW3D.Count

$files = @('Ukr-005_Ukr_GLACommandCenter.ini','Ukr-007_Ukr_Zel_UkraineCommandCenter.ini','Ukr-009_Ukr_Hrom_UkraineCommandCenter.ini','Ukr-011_Ukr_Melnik_UkraineCommandCenter.ini')
foreach ($fn in $files) {
  $p = Join-Path $objDir $fn
  if (-not (Test-Path $p)) { continue }
  $t = [System.IO.File]::ReadAllText($p)
  $objName = [regex]::Match($t, '(?m)^Object\s+(\S+)').Groups[1].Value
  '--- ' + $objName + ' ---'
  $models = [regex]::Matches($t, '(?m)^\s*Model\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
  foreach ($m in $models) {
    if ($m -eq 'NONE' -or $m -eq 'None') { continue }
    $k = $m.ToUpper()
    $where = if ($overlay.ContainsKey($k)) { 'overlay' } elseif ($retailW3D.ContainsKey($k)) { 'retail' } else { '*** UNRESOLVED ***' }
    '   {0,-22} {1}' -f $m, $where
  }
}
