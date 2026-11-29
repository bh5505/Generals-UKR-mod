# _gp_armor_verdict.ps1 - settle the 5-vs-17 question with raw ArmorSet lines, and probe the
# BuildVariations INFO blind spot (does the gate trust a chassis that is itself armourless?).
# Pure ASCII. Read-only.
param([string]$Dir = 'mod\uk\Data\INI\Object', [string]$Base = 'mod\work\INIZH\Data\INI\Object')
$ErrorActionPreference = 'Stop'

function Get-Blocks([string]$dir){
  $out = @()
  foreach($f in (Get-ChildItem $dir -Filter *.ini | Sort-Object Name)){
    $t = [System.IO.File]::ReadAllText($f.FullName)
    foreach($m in [regex]::Matches($t,'(?ms)^Object(Reskin)?\s+(\S+)[ \t]*[^\r\n]*\r?\n(.*?)^End[ \t]*\r?$')){
      $startsAt = ($t.Substring(0,$m.Index) -split "`n").Count
      $out += [pscustomobject]@{ Name=$m.Groups[2].Value; File=$f.Name; Reskin=[bool]$m.Groups[1].Success
                                 Line=$startsAt; Body=$m.Groups[3].Value }
    }
  }
  return $out
}
function ArmorLines([string]$body){
  $r=@()
  foreach($l in ($body -split "`r?`n")){ if($l -match '^[ \t]*(ArmorSet|Armor[ \t]*=)'){ $r += $l.Trim() } }
  return ($r -join ' | ')
}

Write-Host '=== MOD: the 12 that DO carry armour (proves 17/17 is wrong) ==='
$mb = @(Get-Blocks $Dir)
$nArm=0; $nNo=0
foreach($b in $mb){
  if($b.Body -notmatch '(?m)^[ \t]*EditorSorting[ \t]*=[ \t]*VEHICLE'){ continue }
  $al = ArmorLines $b.Body
  if($al){ $nArm++; Write-Host ("  {0,-34} L{1,-5} {2}" -f $b.Name,$b.Line,$al) }
  else   { $nNo++ }
}
Write-Host "MOD VEHICLE-sorted: with ArmorSet=$nArm ; without=$nNo ; total=$($nArm+$nNo)"

Write-Host ''
Write-Host '=== RETAIL: does GLAVehicleTechnicalChassisOne actually carry armour? ==='
Write-Host '(gate says INFO="carried by BuildVariations" without ever opening the chassis)'
$rb = @(Get-Blocks $Base)
foreach($nm in @('GLAVehicleTechnical','GLAVehicleTechnicalChassisOne','GLAVehicleTechnicalChassisTwo','GLAVehicleTechnicalChassisThree')){
  $b = $rb | Where-Object { $_.Name -eq $nm } | Select-Object -First 1
  if($b){ Write-Host ("  {0,-34} {1,-22} L{2,-5} armor='{3}'" -f $nm,$b.File,$b.Line,(ArmorLines $b.Body)) }
  else  { Write-Host ("  {0,-34} NOT FOUND" -f $nm) }
}

Write-Host ''
Write-Host '=== MOD: same question for the Ukrainian Technical ==='
foreach($nm in @('Ukr_GAVehicleTechnical','Ukr_GAVehicleTechnicalChassisOne','Ukr_GAVehicleTechnicalChassisTwo','Ukr_GAVehicleTechnicalChassisThree')){
  $b = $mb | Where-Object { $_.Name -eq $nm } | Select-Object -First 1
  if($b){ Write-Host ("  {0,-34} {1,-22} L{2,-5} armor='{3}'" -f $nm,$b.File,$b.Line,(ArmorLines $b.Body)) }
  else  { Write-Host ("  {0,-34} NOT FOUND IN TREE" -f $nm) }
}

Write-Host ''
Write-Host '=== MOD: full block name list (70) to check the orchestrator miscounted a lane ==='
$mb | ForEach-Object { Write-Host ("  {0,-36} {1,-32} reskin={2}" -f $_.Name,$_.File,$_.Reskin) }
