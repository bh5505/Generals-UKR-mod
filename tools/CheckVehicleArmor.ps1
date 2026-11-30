# CheckVehicleArmor.ps1 - does every faction VEHICLE/STRUCTURE object ship an ArmorSet?
#
# WHY THIS EXISTS
#   Five Ukraine vehicles shipped with no ArmorSet: the tank line, the Shuttka (100 dps),
#   the Technical, the HIMARS truck and one decoy. Consequence, traced in engine source:
#     ThingTemplate::findArmorTemplateSet -> m_armorTemplateSetFinder.findBestInfo  (ThingTemplate.cpp:1396)
#     SparseMatchFinder::findBestInfoSlow returns nullptr for an empty vector      (SparseMatchFinder.h:126-189)
#     ActiveBody::validateArmorAndDamageFX: `if (set && ...)` never runs, so m_curArmor
#       and m_curDamageFX stay default                                     (ActiveBody.cpp:251-268)
#     Armor::adjustDamage: `m_template ? ... : damage`  => 1.00x, no resistances    (Armor.h:77-80)
#     ActiveBody::doDamageFX: `if (m_curDamageFX)` => NO hit feedback at all        (ActiveBody.cpp:328)
#   Retail has 0 armourless vehicles in 294. Nothing in tools\ checked, which is why it shipped.
#
# ALLOW-LIST RULES (so this never false-positives):
#   * a VEHICLE may legally be armourless if it declares BuildVariations -- retail keeps the
#     armour on the chassis (GLAVehicle.ini:4690-4706). We report that case separately as INFO,
#     and we FAIL it only if the named variation objects do not exist (the silent-shell trap).
#   * DELIBERATE armourless exceptions are listed in $Intentional below.
#
# Usage:  powershell -File tools\CheckVehicleArmor.ps1
#         powershell -File tools\CheckVehicleArmor.ps1 -SelfTest
#
# Pure ASCII. Read-only.

param(
  [string]$Overlay = 'mod\uk\Data\INI\Object',
  [string]$Base    = 'mod\work\INIZH\Data\INI\Object',
  [string]$ArmorOverlay = '',
  [string]$ArmorBase = '',
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$RepoRoot = Split-Path $PSScriptRoot -Parent
if (-not $ArmorOverlay) { $ArmorOverlay = Join-Path $RepoRoot 'mod\uk\Data\INI\Armor' }
if (-not $ArmorBase)    { $ArmorBase    = Join-Path $RepoRoot 'mod\work\INIZH\Data\INI\Armor' }

# Objects that are knowingly armourless, with the reason. Keep this SHORT.
$Intentional = @{
  # none yet
}

$script:LegalArmor = @{}
$script:RetailArmorResolved = $false

function Import-ArmorNames([string]$dir) {
  if (-not (Test-Path $dir)) { return }
  $armorIni = Join-Path $dir 'Armor.ini'
  if (Test-Path $armorIni) { $script:RetailArmorResolved = $true }
  foreach ($f in (Get-ChildItem $dir -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    $at = [System.IO.File]::ReadAllText($f.FullName)
    foreach ($m in [regex]::Matches($at, '(?m)^Armor\s+([A-Za-z][A-Za-z0-9_]+)\s*(?:;.*)?$')) {
      $script:LegalArmor[$m.Groups[1].Value] = 1
    }
  }
}

function Import-ArmorAllowlist([string]$path) {
  if (-not (Test-Path $path)) { return }
  foreach ($line in [System.IO.File]::ReadAllLines($path)) {
    if ($line -match '^\s*#') { continue }
    if ($line -match '^\s*([A-Za-z][A-Za-z0-9_]+)\s*$') {
      $script:LegalArmor[$Matches[1]] = 1
    }
  }
}

Import-ArmorNames $ArmorBase
Import-ArmorNames $ArmorOverlay
if (-not $script:RetailArmorResolved) {
  Import-ArmorAllowlist (Join-Path $RepoRoot 'tools\qc\RetailArmorAllowlist.txt')
}

function Get-ArmorSetNames([string]$body) {
  $names = @()
  $lines = $body -split "`r?`n"
  $inSet = $false
  foreach ($ln in $lines) {
    if ($ln -match '(?m)^\s*ArmorSet\b') { $inSet = $true; continue }
    if ($inSet -and $ln -match '(?m)^\s*Armor\s*=\s*(\S+)') { $names += $Matches[1] }
    if ($inSet -and $ln -match '(?m)^\s*End\s*$') { $inSet = $false }
  }
  return $names
}

function Get-ObjectBlocks([string]$dir){
  $out = @()
  if(-not (Test-Path $dir)){ return $out }
  foreach($f in (Get-ChildItem $dir -Filter *.ini)){
    $text = [System.IO.File]::ReadAllText($f.FullName)
    # NOTE 1: retail INIs are CRLF. `$` matches before \n, so the pattern must allow the \r.
    # NOTE 2: chassis/reskin variants use `ObjectReskin <name> <from>` -- the name that
    #         BuildVariations references is the FIRST token, and the header line may carry a
    #         trailing token. Miss either and you falsely report retail's own Technical as broken
    #         (this self-test caught exactly that, twice).
    foreach($m in [regex]::Matches($text, '(?ms)^Object(?:Reskin)?\s+(\S+)[ \t]*(?:[^\r\n]*)?\r?\n(.*?)^End[ \t]*\r?$')){
      $out += [pscustomobject]@{
        Name = $m.Groups[1].Value
        Body = $m.Groups[2].Value
        File = $f.Name
      }
    }
  }
  return $out
}

function Analyse([object[]]$blocks, [string]$dir){
  $findings = @()
  # every Object name in the tree, for BuildVariations resolution
  $names = @{}
  foreach($b in $blocks){ $names[$b.Name] = 1 }

  foreach($b in $blocks){
    $kind = if($b.Body -match '(?m)^\s*KindOf\s*=\s*(.+)$'){ $Matches[1] } else { '' }
    if($kind -notmatch 'VEHICLE|STRUCTURE'){ continue }
    if($kind -match 'PROJECTILE|DRAWABLE_ONLY|IMMOBILE\s*$'){ }
    # projectiles are legitimately armourless in retail
    if($kind -match 'PROJECTILE'){ continue }

    # Retail legitimately ships armourless scenery / sounds (fences, statues, AvalancheSound).
    # EditorSorting is the clean discriminator: a real unit is VEHICLE / STRUCTURE / INFANTRY;
    # props are MISC_MAN_MADE / SYSTEM. Verified against retail before adopting it.
    $sort = if($b.Body -match '(?m)^\s*EditorSorting\s*=\s*(\S+)'){ $Matches[1] } else { '' }
    if($sort -notmatch '^(VEHICLE|STRUCTURE|INFANTRY)$'){ continue }

    $hasArmor = ($b.Body -match '(?m)^\s*ArmorSet')
    if ($hasArmor) {
      $armorNames = @(Get-ArmorSetNames $b.Body)
      if ($armorNames.Count -eq 0) {
        $findings += [pscustomobject]@{
          Name=$b.Name; File=$b.File; Kind='FAIL'
          Message='ArmorSet present but no Armor = line (empty set)'
        }
        continue
      }
      if ($script:LegalArmor.Count -gt 0) {
        $bad = @($armorNames | Where-Object { -not $script:LegalArmor.ContainsKey($_) })
        if ($bad.Count -gt 0) {
          $findings += [pscustomobject]@{
            Name=$b.Name; File=$b.File; Kind='FAIL'
            Message="ArmorSet references unknown armour name(s): $($bad -join ', ')"
          }
        }
      }
      continue
    }

    $bvLine = if($b.Body -match '(?m)^\s*BuildVariations\s*=\s*(.+)$'){ $Matches[1].Trim() } else { '' }
    if($bvLine){
      $missing = @()
      foreach($v in ($bvLine -split '\s+')){ if($v -and -not $names.ContainsKey($v)){ $missing += $v } }
      if($missing.Count -gt 0){
        $findings += [pscustomobject]@{
          Name=$b.Name; File=$b.File; Kind='FAIL'
          Message="no ArmorSet and BuildVariations points at $($missing.Count) undefined object(s): $($missing -join ', ')"
        }
      } else {
        $findings += [pscustomobject]@{
          Name=$b.Name; File=$b.File; Kind='INFO'
          Message="no ArmorSet on the shell; carried by its BuildVariations (legal retail pattern)"
        }
      }
      continue
    }

    if($Intentional.ContainsKey($b.Name)){ continue }

    $findings += [pscustomobject]@{
      Name=$b.Name; File=$b.File; Kind='FAIL'
      Message='no ArmorSet and no BuildVariations => 1.00x damage from every type, no damage FX'
    }
  }
  return $findings
}

# ------------------------------------------------------------------------------------ SelfTest
if($SelfTest){
  Write-Host '=== CheckVehicleArmor -SelfTest (inject faults, prove the rule fires) ==='
  # Retail Armor.ini may be absent in CI; seed the names the injected good cases use.
  $script:LegalArmor['TankArmor'] = 1
  $script:LegalArmor['StructureArmor'] = 1
  $names = @('Faulty_NoArmor','Faulty_BadVariation','Good_HasArmor','Good_Structure','Ignore_Projectile','Ignore_Infantry','Faulty_Structure_NoArmor','Ignore_Prop','Faulty_BadArmorName')
  $bodies = @(
    "EditorSorting = VEHICLE`r`nKindOf = PRELOAD SELECTABLE CAN_ATTACK VEHICLE SCORE`r`nBuildCost = 100`r`n",
    "EditorSorting = VEHICLE`r`nKindOf = PRELOAD SELECTABLE CAN_ATTACK VEHICLE SCORE`r`nBuildVariations = NoSuchChassis`r`n",
    "EditorSorting = VEHICLE`r`nKindOf = PRELOAD SELECTABLE CAN_ATTACK VEHICLE SCORE`r`nArmorSet`r`n  Armor = TankArmor`r`nEnd`r`n",
    "EditorSorting = STRUCTURE`r`nKindOf = PRELOAD STRUCTURE MP_COUNT_FOR_VICTORY SCORE_CREATE`r`nArmorSet`r`n  Armor = StructureArmor`r`nEnd`r`n",
    "EditorSorting = VEHICLE`r`nKindOf = PRELOAD PROJECTILE`r`n",
    "EditorSorting = INFANTRY`r`nKindOf = PRELOAD SELECTABLE CAN_ATTACK INFANTRY SCORE`r`n",
    "EditorSorting = STRUCTURE`r`nKindOf = PRELOAD STRUCTURE IMMOBILE MP_COUNT_FOR_VICTORY SCORE_CREATE`r`n",
    "EditorSorting = MISC_MAN_MADE`r`nKindOf = PRELOAD STRUCTURE IMMOBILE FORCEATTACKABLE`r`n",
    "EditorSorting = VEHICLE`r`nKindOf = PRELOAD SELECTABLE CAN_ATTACK VEHICLE SCORE`r`nArmorSet`r`n  Armor = NoSuchArmorAT_ALL`r`nEnd`r`n"
  )
  $wants = @('FAIL','FAIL','PASS','PASS','PASS','PASS','FAIL','PASS','FAIL')
  $fails = 0
  for($i=0; $i -lt $names.Count; $i++){
    $blk = [pscustomobject]@{ Name=$names[$i]; Body=$bodies[$i]; File='selftest' }
    $r = @(Analyse @($blk) '')
    $got = if(@($r | Where-Object { $_.Kind -eq 'FAIL' }).Count -gt 0){ 'FAIL' } else { 'PASS' }
    $ok = ($got -eq $wants[$i])
    if(-not $ok){ $fails++ }
    Write-Host ("  {0,-22} want={1,-4} got={2,-4} {3}" -f $names[$i], $wants[$i], $got, $(if($ok){'ok'}else{'*** WRONG ***'}))
  }
  if($fails -gt 0){ Write-Host "SELFTEST: FAIL - $fails case(s) wrong"; exit 1 }
  Write-Host "SELFTEST: PASS - $($names.Count)/$($names.Count) cases behave as specified"

  # The real rule must also be silent on the retail tree (no false positives on the base).
  $baseBlocks = Get-ObjectBlocks $Base
  $baseFind = @(Analyse $baseBlocks $Base | Where-Object { $_.Kind -eq 'FAIL' })
  Write-Host "retail false positives: $($baseFind.Count) of $($baseBlocks.Count) blocks"
  foreach($f in $baseFind){ Write-Host "   $($f.Name): $($f.Message)" }
  if($baseFind.Count -gt 0){ Write-Host 'SELFTEST: FAIL - rule fires on retail'; exit 1 }
  exit 0
}

# --------------------------------------------------------------------------------------- main
$blocks = Get-ObjectBlocks $Overlay
if($blocks.Count -eq 0){ Write-Host "RESULT: ERROR - no Object blocks found in $Overlay"; exit 2 }

$res  = @(Analyse $blocks $Overlay)
$fail = @($res | Where-Object { $_.Kind -eq 'FAIL' })
$info = @($res | Where-Object { $_.Kind -eq 'INFO' })

Write-Host "=== CheckVehicleArmor ==="
Write-Host "object dir      : $Overlay"
Write-Host "blocks parsed   : $($blocks.Count)"
Write-Host "armour defs     : $($script:LegalArmor.Count) (retail + overlay)"
Write-Host ""
foreach($f in $fail){ Write-Host "FAIL $($f.Name)  [$($f.File)]"; Write-Host "     $($f.Message)" }
foreach($f in $info){ Write-Host "INFO $($f.Name)  [$($f.File)]"; Write-Host "     $($f.Message)" }
Write-Host ""
Write-Host "armourless vehicles/structures : $($fail.Count) FAIL, $($info.Count) INFO"
if($fail.Count -gt 0){ Write-Host "RESULT: FAIL - $($fail.Count) object(s) with no armour"; exit 1 }
Write-Host "RESULT: PASS"
exit 0
