# BarracksEGRetarget.ps1 - point the GARRISONED states of the UKR barracks objects at the
# real EG (garrisoned) models instead of the temporary non-EG stand-ins.
# For each ConditionState containing GARRISONED inside a target object:
#   Model      UKRBARRACKS / UKRBARRACKS_E  -> UKRBARRKSEG<suffix>
#   Animation  UKRBarracks*.UKRBarracks*    -> UKRBarrksEG<suffix>.UKRBarrksEG<suffix>
#   HideSubObject (UKRTARP* lines added by the v1 pass) -> removed (EG_D is real damaged geometry)
# suffix: (D|E) + (N) + (S) from DAMAGED/REALLYDAMAGED + NIGHT + SNOW flags
param(
  [Parameter(Mandatory=$true)][string]$Ini,
  [Parameter(Mandatory=$true)][string[]]$Objects
)
$ErrorActionPreference = 'Stop'
# normalize: comma-joined array args can arrive as ONE string
$objList = [System.Collections.Generic.List[string]]::new()
foreach ($o in $Objects) {
  foreach ($part in ($o -split ',')) { $t = $part.Trim(); if ($t.Length -gt 0) { $objList.Add($t) } }
}
$targets = @{}
foreach ($o in $objList) { $targets[$o] = 1 }
$lines = [System.IO.File]::ReadAllLines($Ini)
$out = [System.Collections.Generic.List[string]]::new()
$inTarget = $false
$garrSuffix = $null
$models = 0; $anims = 0; $hides = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  $line = $lines[$i]
  if ($line -match '^Object\s+(\S+)') {
    $on = $matches[1]
    $inTarget = $targets.ContainsKey($on)
    $garrSuffix = $null
  }
  if ($inTarget) {
    if ($line -match '^\s*ConditionState\s*=\s*(.+)$') {
      $flags = $matches[1]
      $garrSuffix = $null
      if ($flags -match '\bGARRISONED\b') {
        $isE = [bool]($flags -match 'REALLYDAMAGED')
        $isD = (-not $isE) -and [bool]($flags -match '\bDAMAGED\b')
        $isN = [bool]($flags -match '\bNIGHT\b')
        $isS = [bool]($flags -match '\bSNOW\b')
        $suf = ''
        if ($isE) { $suf = 'E' } elseif ($isD) { $suf = 'D' }
        if ($isN) { $suf = $suf + 'N' }
        if ($isS) { $suf = $suf + 'S' }
        $garrSuffix = $suf
      }
    }
    elseif ($line -match '^\s*AliasConditionState\b' -or $line -match '^\s*End\b' -or $line -match '^\s*Draw\s*=') {
      $garrSuffix = $null
    }
    elseif ($null -ne $garrSuffix) {
      if ($line -match '^(\s*Model\s*=\s*)(\S+)$') {
        $val = $matches[2]
        if ($val -eq 'UKRBARRACKS' -or $val -eq 'UKRBARRACKS_E') {
          $nm = 'UKRBARRKSEG' + $garrSuffix
          $line = $matches[1] + $nm
          $models++
        }
      }
      elseif ($line -match '^(\s*Animation\s*=\s*)(\S+)$') {
        $val = $matches[2]
        $dot = $val.IndexOf('.')
        if ($dot -gt 0) {
          $filePart = $val.Substring(0, $dot)
          if ($filePart -eq 'UKRBarracks' -or $filePart -eq 'UKRBarracks_E') {
            $nm = 'UKRBarrksEG' + $garrSuffix + '.' + 'UKRBarrksEG' + $garrSuffix
            $line = $matches[1] + $nm
            $anims++
          }
        }
      }
      elseif ($line -match '^\s*HideSubObject\s*=\s*(\S.*)$') {
        if ($matches[1] -match 'UKRTARP') { $hides++; continue }
      }
    }
  }
  $out.Add($line)
}
[System.IO.File]::WriteAllLines($Ini, $out, (New-Object System.Text.UTF8Encoding($false)))
'retargeted: models=' + $models + ' anims=' + $anims + ' hidesRemoved=' + $hides
