# BarracksRetarget.ps1 - retarget UKR barracks Model/Animation lines to UKR W3D models.
# Scope: ModuleTag_01 state blocks of the given objects (main + garrisoned + construction).
# Rules:
#   clean day/night/snow/nightsnow states -> Model UKRBARRACKS  / Anim UKRBarracks.UKRBarracks
#   damaged states (not REALLYDAMAGED)    -> Model UKRBARRACKS + HideSubObject tarps (day geometry, tarps down)
#   extreme/rubble states                 -> Model UKRBARRACKS_E / Anim UKRBarracks_E.UKRBarracks_E
#   A4/A6 construction-fence models (ModuleTag_02) are left untouched (no base files; invisible as in base).
param(
  [Parameter(Mandatory=$true)][string]$Ini,
  [Parameter(Mandatory=$true)][string[]]$Objects
)
$ErrorActionPreference = 'Stop'
# normalize: comma-joined array args can arrive as ONE string
$objList = [System.Collections.Generic.List[string]]::new()
foreach ($o in $Objects) {
  foreach ($part in ($o -split ',')) {
    $t = $part.Trim()
    if ($t.Length -gt 0) { $objList.Add($t) }
  }
}
$Objects = $objList.ToArray()
$lines = [System.IO.File]::ReadAllLines($Ini)
$tarps = 'UKRTARP01 UKRTARP02 UKRTARP03 UKRTARP04 UKRTARP05 UKRTARP06 UKRFLOWTARP01 UKRFLOWTARP02 UKRFLOWTARP03 UKRFLOWTARP04'
$animDay = 'UKRBarracks.UKRBarracks'
$animExt = 'UKRBarracks_E.UKRBarracks_E'
# model map (case-insensitive keys)
$modelMap = @{}
$modelMap['UBBARRACKS'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_S'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_N'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_NS'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_D'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_DS'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_DN'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_DNS'] = 'UKRBARRACKS'
$modelMap['UBBARRACKS_E'] = 'UKRBARRACKS_E'
$modelMap['UBBARRACKS_ES'] = 'UKRBARRACKS_E'
$modelMap['UBBARRACKS_EN'] = 'UKRBARRACKS_E'
$modelMap['UBBARRACKS_ENS'] = 'UKRBARRACKS_E'
$modelMap['UBBARRKSEG'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_S'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_N'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_NS'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_D'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_DS'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_DN'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_DNS'] = 'UKRBARRACKS'
$modelMap['UBBARRKSEG_E'] = 'UKRBARRACKS_E'
$modelMap['UBBARRKSEG_ES'] = 'UKRBARRACKS_E'
$modelMap['UBBARRKSEG_EN'] = 'UKRBARRACKS_E'
$modelMap['UBBARRKSEG_ENS'] = 'UKRBARRACKS_E'
# animation file-part map (text before the first dot, case-insensitive)
$animMap = @{}
$animMap['UBBARRACKS'] = $animDay
$animMap['UBBARRACKS_S'] = $animDay
$animMap['UBBARRACKS_N'] = $animDay
$animMap['UBBARRACKS_NS'] = $animDay
$animMap['UBBARRACKS_D'] = $animDay
$animMap['UBBARRACKS_DS'] = $animDay
$animMap['UBBARRACKS_DN'] = $animDay
$animMap['UBBARRACKS_DNS'] = $animDay
$animMap['UBBARRKSEG'] = $animDay
$animMap['UBBARRKSEG_S'] = $animDay
$animMap['UBBARRKSEG_N'] = $animDay
$animMap['UBBARRKSEG_NS'] = $animDay
$animMap['UBBARRKSEG_D'] = $animDay
$animMap['UBBARRKSEG_DS'] = $animDay
$animMap['UBBARRKSEG_DN'] = $animDay
$animMap['UBBARRKSEG_DNS'] = $animDay
$animMap['UBBARRACKS_E'] = $animExt
$animMap['UBBARRACKS_ES'] = $animExt
$animMap['UBBARRACKS_EN'] = $animExt
$animMap['UBBARRACKS_ENS'] = $animExt
$animMap['UBBARRKSEG_E'] = $animExt
$animMap['UBBARRKSEG_ES'] = $animExt
$animMap['UBBARRKSEG_EN'] = $animExt
$animMap['UBBARRKSEG_ENS'] = $animExt
# damaged family (gets HideSubObject) = damaged, not extreme
$damagedSet = @{}
$damagedSet['UBBARRACKS_D'] = 1
$damagedSet['UBBARRACKS_DS'] = 1
$damagedSet['UBBARRACKS_DN'] = 1
$damagedSet['UBBARRACKS_DNS'] = 1
$damagedSet['UBBARRKSEG_D'] = 1
$damagedSet['UBBARRKSEG_DS'] = 1
$damagedSet['UBBARRKSEG_DN'] = 1
$damagedSet['UBBARRKSEG_DNS'] = 1

$targets = @{}
foreach ($o in $Objects) { $targets[$o] = 1 }
$out = [System.Collections.Generic.List[string]]::new()
$inTarget = $false
$modelsChanged = 0
$animsChanged = 0
$hidesAdded = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  $line = $lines[$i]
  if ($line -match '^Object\s+(\S+)') {
    $on = $matches[1]
    $inTarget = $targets.ContainsKey($on)
  }
  if ($inTarget) {
    if ($line -match '^(\s*Model\s*=\s*)(\S+)$') {
      $old = $matches[2]
      $oldU = $old.ToUpper()
      if ($modelMap.ContainsKey($oldU)) {
        $new = $modelMap[$oldU]
        $line = ($matches[1] + $new).TrimEnd()
        $modelsChanged++
        if ($damagedSet.ContainsKey($oldU)) {
          $indWs = [regex]::Match($matches[1], '^\s*').Value
          $hideLine = $indWs + 'HideSubObject = ' + $tarps
          $out.Add($line)
          $out.Add($hideLine)
          $hidesAdded++
          continue
        }
      }
    }
    elseif ($line -match '^(\s*Animation\s*=\s*)(\S+)$') {
      $val = $matches[2]
      $dot = $val.IndexOf('.')
      if ($dot -gt 0) {
        $filePartU = $val.Substring(0, $dot).ToUpper()
        if ($animMap.ContainsKey($filePartU)) {
          $line = ($matches[1] + $animMap[$filePartU]).TrimEnd()
          $animsChanged++
        }
      }
    }
  }
  $out.Add($line)
}
[System.IO.File]::WriteAllLines($Ini, $out, (New-Object System.Text.UTF8Encoding($false)))
Write-Output ('retargeted: models=' + $modelsChanged + ' anims=' + $animsChanged + ' hides=' + $hidesAdded)
