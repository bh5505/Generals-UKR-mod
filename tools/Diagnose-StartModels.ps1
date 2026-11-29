# Diagnose-StartModels.ps1
# Symptom: Ukraine vs Ukraine => instant "you win".
# Engine fact: a player is defeated when they own ZERO objects
# (VictoryConditions::hasSinglePlayerBeenDefeated, both NOUNITS|NOBUILDINGS set).
# GameLogic::placeNetworkBuildingsForPlayer returns early if placeObjectAtPosition yields null,
# which happens when TheThingFactory->newObject() fails -- e.g. the model in the Draw module
# cannot be loaded.
# So: does every Ukraine starting building have a Draw module whose W3D model actually exists
# in the shipped archive?
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'
$w3dDir = Join-Path $root 'mod\uk\Art\W3D'

$targets = @(
  @('Ukr-005_Ukr_GLACommandCenter.ini','Ukr_GLACommandCenter'),
  @('Ukr-007_Ukr_Zel_UkraineCommandCenter.ini','Ukr_Zel_UkraineCommandCenter'),
  @('Ukr-009_Ukr_Hrom_UkraineCommandCenter.ini','Ukr_Hrom_UkraineCommandCenter'),
  @('Ukr-011_Ukr_Melnik_UkraineCommandCenter.ini','Ukr_Melnik_UkraineCommandCenter')
)

# every W3D file available in the overlay (plus retail-inherited names are checked separately)
$overlayW3D = @{}
foreach ($f in (Get-ChildItem $w3dDir -Filter '*.w3d' -ErrorAction SilentlyContinue)) {
  $overlayW3D[$f.BaseName.ToUpper()] = $f.Name
}
'   W3D models in overlay: ' + $overlayW3D.Count
''
'the starting buildings:'

foreach ($t in $targets) {
  $p = Join-Path $objDir $t[0]
  if (-not (Test-Path $p)) { '   MISSING FILE: ' + $t[0]; continue }
  $lines = [System.IO.File]::ReadAllLines($p)

  # collect every Model = line (these are the W3D file basenames, no extension)
  $models = @()
  for ($i=0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^\s*Model\s*=\s*(\S+)') { $models += $matches[1] }
  }
  $models = $models | Select-Object -Unique

  '--- ' + $t[1] + ' ---'
  '   Model references in Draw blocks: ' + $models.Count
  $missing = @()
  foreach ($m in $models) {
    $key = $m.ToUpper()
    $inOverlay = $overlayW3D.ContainsKey($key)
    if (-not $inOverlay) { $missing += $m }
    '     {0,-24} {1}' -f $m, $(if ($inOverlay) { 'OK overlay' } else { 'not in overlay (may be retail)' })
  }
  ''
}
