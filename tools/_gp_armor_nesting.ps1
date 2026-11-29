# _gp_armor_nesting.ps1 - (a) are the 12 ArmorSets at object top level or nested in a module?
#                        (b) do the armour names resolve against retail Armor.ini?
#                        (c) is any ArmorSet empty?
# Pure ASCII. Read-only.
param([string]$Dir = 'mod\uk\Data\INI\Object', [string]$Base = 'mod\work\INIZH\Data\INI\Object')
$ErrorActionPreference = 'Stop'

# --- (b) the set of legal armour names ---
$armorFile = Join-Path $Base 'Armor.ini'
if(-not (Test-Path $armorFile)){
  $armorFile = @(Get-ChildItem (Split-Path -Parent $Base) -Recurse -Filter 'Armor.ini' -ErrorAction SilentlyContinue)[0].FullName
}
$legal = @{}
if($armorFile -and (Test-Path $armorFile)){
  $at = [System.IO.File]::ReadAllText($armorFile)
  foreach($m in [regex]::Matches($at,'(?m)^Armor\s+(\S+)')){ $legal[$m.Groups[1].Value]=1 }
  Write-Host "Armor.ini: $armorFile -> $($legal.Count) armour definitions"
} else {
  Write-Host "Armor.ini NOT FOUND (cannot resolve armour names)"
}

function Get-Blocks([string]$dir){
  $out = @()
  foreach($f in (Get-ChildItem $dir -Filter *.ini | Sort-Object Name)){
    $t = [System.IO.File]::ReadAllText($f.FullName)
    foreach($m in [regex]::Matches($t,'(?ms)^Object(Reskin)?\s+(\S+)[ \t]*[^\r\n]*\r?\n(.*?)^End[ \t]*\r?$')){
      $out += [pscustomobject]@{ Name=$m.Groups[2].Value; File=$f.Name; Body=$m.Groups[3].Value }
    }
  }
  return $out
}

Write-Host ''
Write-Host '=== MOD: nesting + resolution of every ArmorSet in a VEHICLE-sorted block ==='
foreach($b in (Get-Blocks $Dir)){
  if($b.Body -notmatch '(?m)^[ \t]*EditorSorting[ \t]*=[ \t]*VEHICLE'){ continue }
  $lines = $b.Body -split "`r?`n"
  $depth = 0
  $sets = @()
  for($i=0; $i -lt $lines.Count; $i++){
    $l = $lines[$i]
    if($l -match '^([ \t]*)ArmorSet\b'){
      # capture $Matches into a local IMMEDIATELY - the depth checks below overwrite it
      $ind = $Matches[1].Length
      $sets += [pscustomobject]@{ Line=$i; Indent=$ind; Depth=$depth }
    }
    if($l -match '^[ \t]*(Draw|Body|Behavior|Locomotor|ArmorSet)\b'){ $depth++ }
    if($l -match '^[ \t]*End[ \t]*$'){ if($depth -gt 0){ $depth-- } }
  }
  if($sets.Count -eq 0){ continue }
  $names = @()
  foreach($s in $sets){
    # grab the Armor line(s) inside this ArmorSet
    for($j=$s.Line+1; $j -lt [Math]::Min($s.Line+12,$lines.Count); $j++){
      if($lines[$j] -match '^[ \t]*Armor[ \t]*=[ \t]*(\S+)'){ $names += $Matches[1] }
      if($lines[$j] -match '^[ \t]*End[ \t]*$'){ break }
    }
  }
  $bad = @()
  foreach($n in $names){ if($legal.Count -gt 0 -and -not $legal.ContainsKey($n)){ $bad += $n } }
  $indents = ($sets | ForEach-Object { $_.Indent }) -join ','
  $verdict = if($bad.Count -gt 0){ "UNRESOLVED: $($bad -join ',')" } elseif($names.Count -eq 0){ 'EMPTY ArmorSet' } else { 'ok' }
  Write-Host ("  {0,-34} sets={1} indents=[{2}] armor=[{3}] {4}" -f $b.Name,$sets.Count,$indents,($names -join ','),$verdict)
}
