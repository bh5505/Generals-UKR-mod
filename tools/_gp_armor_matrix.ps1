# _gp_armor_matrix.ps1 - full 17-row matrix for the mod tree, plus retail CINE check.
# Pure ASCII. Read-only.
param([string]$Dir = 'mod\uk\Data\INI\Object', [string]$Base = 'mod\work\INIZH\Data\INI\Object')
$ErrorActionPreference = 'Stop'

function Get-Blocks([string]$dir,[string]$filter){
  $out = @()
  foreach($f in (Get-ChildItem $dir -Filter $filter | Sort-Object Name)){
    $t = [System.IO.File]::ReadAllText($f.FullName)
    foreach($m in [regex]::Matches($t,'(?ms)^Object(Reskin)?\s+(\S+)[ \t]*[^\r\n]*\r?\n(.*?)^End[ \t]*\r?$')){
      $out += [pscustomobject]@{ Name=$m.Groups[2].Value; File=$f.Name; Reskin=[bool]$m.Groups[1].Success
                                 Start=($m.Index); Body=$m.Groups[3].Value }
    }
  }
  return $out
}
function Field([string]$body,[string]$name){
  if($body -match "(?m)^[ \t]*$name[ \t]*=[ \t]*([^\r\n#]*)"){ return $Matches[1].Trim() }
  return ''
}
function HasArmor([string]$body){
  return [bool](($body -match '(?m)^[ \t]*ArmorSet\b') -or ($body -match '(?m)^[ \t]*Armor[ \t]*='))
}

Write-Host '=== MOD: every VEHICLE block, 17 rows ==='
$mb = @(Get-Blocks $Dir '*.ini')
$i=0
foreach($b in $mb){
  if((Field $b.Body 'EditorSorting') -notmatch '^VEHICLE'){ continue }
  $i++
  $bv = Field $b.Body 'BuildVariations'
  $lines = ($b.Body -split "`n").Count
  Write-Host ("{0,2}. {1,-34} reskin={2,-5} armor={3,-5} BuildVariations='{4}' lines={5} file={6}" -f `
    $i,$b.Name,$b.Reskin,(HasArmor $b.Body),$bv,$lines,$b.File)
}

Write-Host ''
Write-Host '=== MOD: name-collision / nested-End check (headers vs col-0 End) ==='
$hdr = 0; $end = 0
foreach($f in (Get-ChildItem $Dir -Filter *.ini)){
  $t = [System.IO.File]::ReadAllText($f.FullName)
  $hdr += ([regex]::Matches($t,'(?m)^Object(Reskin)?\s+\S')).Count
  $end += ([regex]::Matches($t,'(?m)^End[ \t]*\r?$')).Count
}
Write-Host "col-0 Object headers: $hdr ; col-0 End lines: $end ; delta: $($end-$hdr)"

Write-Host ''
Write-Host '=== RETAIL: is CINE_Sun really EditorSorting=VEHICLE? ==='
foreach($b in (Get-Blocks $Base '*.ini')){
  if($b.Name -in @('CINE_Sun','CINE_Moon','CINEExplBox','RocketBomb','GLAVehicleTechnical')){
    Write-Host ("{0,-26} {1,-22} sort='{2}' kind='{3}' armor={4}" -f `
      $b.Name,$b.File,(Field $b.Body 'EditorSorting'),(Field $b.Body 'KindOf'),(HasArmor $b.Body))
  }
}
