# _gp_reconcile_armor.ps1 - reconcile the two armour counts (gate=5, orchestrator=17).
# Plain block scan: every Object/ObjectReskin block, report EditorSorting, KindOf, ArmorSet presence.
# Pure ASCII. Read-only.
param([string]$Dir = 'mod\uk\Data\INI\Object', [string]$Base = 'mod\work\INIZH\Data\INI\Object')
$ErrorActionPreference = 'Stop'

function Get-Blocks([string]$dir){
  $out = @()
  foreach($f in (Get-ChildItem $dir -Filter *.ini | Sort-Object Name)){
    $t = [System.IO.File]::ReadAllText($f.FullName)
    foreach($m in [regex]::Matches($t,'(?ms)^Object(Reskin)?\s+(\S+)[ \t]*[^\r\n]*\r?\n(.*?)^End[ \t]*\r?$')){
      $out += [pscustomobject]@{ Name=$m.Groups[2].Value; File=$f.Name; Reskin=[bool]$m.Groups[1].Success; Body=$m.Groups[3].Value }
    }
  }
  return $out
}

function Field([string]$body,[string]$name){
  # NOTE: capture $Matches into a local immediately - the NEXT -match overwrites it.
  if($body -match "(?m)^[ \t]*$name[ \t]*=[ \t]*([^\r\n#]*)"){ return $Matches[1].Trim() }
  return ''
}

foreach($set in @(@{D=$Dir;L='MOD'}, @{D=$Base;L='RETAIL'})){
  $blocks = @(Get-Blocks $set.D)
  if($blocks.Count -eq 0){ Write-Host "$($set.L): dir not found / empty: $($set.D)"; continue }
  Write-Host "=== $($set.L)  $($set.D) ==="
  Write-Host "blocks parsed: $($blocks.Count)"
  $veh=0; $noArmor=0
  foreach($b in $blocks){
    $sort = Field $b.Body 'EditorSorting'
    $kind = Field $b.Body 'KindOf'
    $hasArmor = ($b.Body -match '(?m)^[ \t]*ArmorSet\b')
    $hasArmorLine = ($b.Body -match '(?m)^[ \t]*Armor[ \t]*=[ \t]*\S')
    if($sort -notmatch '^VEHICLE'){ continue }
    $veh++
    if(-not ($hasArmor -or $hasArmorLine)){
      $noArmor++
      Write-Host ("ARMORLESS-{0,-6} {1,-34} {2,-32} KindOf={3}" -f 'VEH', $b.Name, $b.File, $kind)
    }
  }
  Write-Host "EditorSorting=VEHICLE blocks: $veh ; of those armourless: $noArmor"
  Write-Host ''
}
