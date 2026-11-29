# audio-matrix.ps1 -- read-only. Per-object x per-field value table.
param([string]$Root = "C:\Users\libby\Default Project")
$objDir = Join-Path $Root 'mod\uk\Data\INI\Object'
$rows = @()
Get-ChildItem $objDir -File | ForEach-Object {
  $file = $_.Name; $obj = $null
  foreach ($raw in (Get-Content $_.FullName)) {
    if ($raw -match '^Object\s+(\S+)\s*$') { $obj = $Matches[1]; continue }
    if ($raw -match '^\s+(Voice\w+)\s*=\s*([^\s;]+)') {
      $rows += [pscustomobject]@{ Obj = $obj; Field = $Matches[1]; Val = $Matches[2] }
    }
  }
}
$rows | Export-Csv (Join-Path $env:TEMP 'matrix.csv') -NoTypeInformation

# pivot
$fields = @('VoiceSelect','VoiceMove','VoiceAttack','VoiceGuard','VoiceCreate','VoiceEnter','VoiceEnterHostile','VoiceFear','VoiceGarrison','VoiceGetHealed','VoiceTaskComplete','VoiceAttackAir','VoiceCrush','VoiceSubdue','VoiceSalvage','VoiceUnload','VoiceEject','VoiceLowFuel','VoicePrimaryWeaponMode','VoiceSecondaryWeaponMode','VoiceDisarm','VoiceRepair','VoiceSupply','VoiceBuildResponse','VoiceNoBuild','VoiceMoveUpgraded','VoiceStealCashComplete','VoiceDisableVehicleComplete','VoiceCaptureBuildingComplete')
"OBJ`t" + ($fields -join "`t") | Write-Output
foreach ($g in ($rows | Group-Object Obj | Sort-Object Name)) {
  $vals = @()
  foreach ($f in $fields) {
    $m = $g.Group | Where-Object { $_.Field -eq $f }
    if ($m) {
      $v = $m[0].Val
      if ($v -match '^NoSound') { $v = '--SILENT--' }
      $vals += $v
    } else { $vals += '.' }
  }
  "$($g.Name)`t" + ($vals -join "`t") | Write-Output
}
