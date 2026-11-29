# _gp_armor_blindspots.ps1 - does CheckVehicleArmor have blind spots? Inject three faults.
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
  if($body -match "(?m)^[ \t]*$name[ \t]*=[ \t]*([^\r\n#]*)"){ return $Matches[1].Trim() }
  return ''
}

# BLIND SPOT 1 + 2: the gate filters on EditorSorting BEFORE it looks at KindOf.
# Which real tree blocks would it skip entirely?
Write-Host '=== BLIND SPOT 1: KindOf contains VEHICLE but EditorSorting is absent/other ==='
foreach($set in @(@{D=$Dir;L='MOD'},@{D=$Base;L='RETAIL'})){
  $n=0; $samples=@()
  foreach($b in (Get-Blocks $set.D)){
    $kind = Field $b.Body 'KindOf'
    if($kind -notmatch '\bVEHICLE\b'){ continue }
    $sort = Field $b.Body 'EditorSorting'
    if($sort -match '^(VEHICLE|STRUCTURE|INFANTRY)$'){ continue }
    $n++
    if($samples.Count -lt 8){ $samples += "$($b.Name)[$($b.File) sort='$sort']" }
  }
  Write-Host "$($set.L): $n KindOf=VEHICLE block(s) skipped by the gate's EditorSorting filter"
  foreach($s in $samples){ Write-Host "    $s" }
}

Write-Host ''
Write-Host '=== BLIND SPOT 2: STRUCTURE blocks the gate reads but retail precedent ==='
foreach($set in @(@{D=$Dir;L='MOD'},@{D=$Base;L='RETAIL'})){
  $tot=0; $no=0; $samp=@()
  foreach($b in (Get-Blocks $set.D)){
    if((Field $b.Body 'EditorSorting') -notmatch '^STRUCTURE$'){ continue }
    $tot++
    if(-not (($b.Body -match '(?m)^[ \t]*ArmorSet\b') -or ($b.Body -match '(?m)^[ \t]*Armor[ \t]*='))){
      $no++
      if($samp.Count -lt 10){ $samp += "$($b.Name)[$($b.File)] KindOf=$(Field $b.Body 'KindOf')" }
    }
  }
  Write-Host "$($set.L): STRUCTURE-sorted=$tot armourless=$no"
  foreach($s in $samp){ Write-Host "    $s" }
}

Write-Host ''
Write-Host '=== BLIND SPOT 3: ObjectReskin children ==='
foreach($set in @(@{D=$Dir;L='MOD'},@{D=$Base;L='RETAIL'})){
  $r = @((Get-Blocks $set.D) | Where-Object { $_.Reskin })
  Write-Host "$($set.L): ObjectReskin blocks = $($r.Count)"
  foreach($b in $r){ Write-Host "    $($b.Name) [$($b.File)] armor=$(($b.Body -match '(?m)^[ \t]*ArmorSet\b') -or ($b.Body -match '(?m)^[ \t]*Armor[ \t]*='))" }
}

Write-Host ''
Write-Host '=== MOD: buildings with a superweapon-ish role that could be armourless ==='
foreach($b in (Get-Blocks $Dir)){
  $n = $b.Name
  if($n -notmatch 'Himars|Scud|Hole|Command|Superweapon'){ continue }
  Write-Host ("{0,-36} sort='{1}' armor={2}" -f $n,(Field $b.Body 'EditorSorting'),(($b.Body -match '(?m)^[ \t]*ArmorSet\b') -or ($b.Body -match '(?m)^[ \t]*Armor[ \t]*=')))
}
