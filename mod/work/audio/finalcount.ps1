# finalcount.ps1 - apply the A-17 decision map to the census and count
$decisions = @{}  # event name -> decision ('SILENCE','KEEP-MECH','KEEP-SPEECH','MUSIC')
# buildings: faction voice-over selects -> silence
$buildingSelects = @('CommandCenterGLASelect','BarracksGLASelect','WarFactoryGLASelect','SupplyCenterGLASelect','BlackMarketSelect','PalaceSelect','StingerSiteSelect','TunnelNetworkSelect','UndergroundGeneratorSelect','ScudStormSelect','PatriotBatterySelect','AirfieldUSASelect')
foreach ($b in $buildingSelects) { $decisions[$b] = 'SILENCE' }
# tone/role failures -> silence
foreach ($t in @('TerroristVoiceSelect','TerroristVoiceMove','TerroristVoiceAttack','TerroristVoiceFear','TerroristVoiceCreate','TerroristVoiceEnter','TerroristVoiceEnterHostile')) { $decisions[$t] = 'SILENCE' }
foreach ($v in @('BlackLotusVoiceSelect','BlackLotusVoiceMove','BlackLotusVoiceFear','BlackLotusVoiceCaptureComplete','BlackLotusVoiceCreate','BlackLotusVoiceCashComplete','BlackLotusVoiceDisableComplete')) { $decisions[$v] = 'SILENCE' }
foreach ($s in @('TroopCrawlerVoiceSelect','TroopCrawlerVoiceMove','TroopCrawlerVoiceAttack','TroopCrawlerVoiceCreate','TroopCrawlerVoiceCrush','TroopCrawlerVoiceUnload')) { $decisions[$s] = 'SILENCE' }
# mechanical (no speech) -> keep, reclassify as neutral-in-character
$mech = @('BuildingDestroy','BuildingDamagedStateLight','GarrisonEnter','GarrisonExit','StealthOn','StealthOff','AngryMobAmbientLoop','MigAmbientLoop','HumveeEnter','HumveeExit','ScorpionTankMoveStart','TechnicalMoveStart','BombTruckMoveStart','QuadCannonMoveStart','ScudLauncherMoveStart','MarauderTankMoveStart','CrusaderTankMoveStart','TroopCrawlerMoveStart','PilotSoundEject','PilotVoiceEject')
foreach ($m in $mech) { $decisions[$m] = 'KEEP-MECH' }

$c = Import-Csv 'C:\Users\libby\Default Project\mod\work\audio\census-classified.tsv' -Delimiter "`t"
$tot = $c.Count
$sil = 0; $silNames = New-Object System.Collections.Generic.HashSet[string]
$mechKeep = 0
$speechKeep = New-Object System.Collections.Generic.List[string]
foreach ($r in $c) {
  if ($r.val -eq 'NoSound') { continue }
  $d = $decisions[$r.val]
  if ($d -eq 'SILENCE') { $sil++; $null = $silNames.Add($r.val); continue }
  if ($d -eq 'KEEP-MECH') { $mechKeep++; continue }
  $speechKeep.Add(($r.val + ' (' + $r.obj + ')'))
}
'census refs total:            ' + $tot
'already NoSound:              ' + (($c | Where-Object val -eq 'NoSound').Count)
'PROPOSED -> silenced refs:    ' + $sil
'distinct events silenced:     ' + $silNames.Count
'mechanical keep (no speech):  ' + $mechKeep
'foreign SPEECH remaining:     ' + $speechKeep.Count
''
'=== remaining speech sets (distinct, by refs) ==='
$speechKeep | ForEach-Object { ($_ -split ' \(')[0] } | Group-Object | Sort-Object Count -Descending | ForEach-Object { '{0}`t{1}' -f $_.Count, $_.Name }
''
'=== remaining speech refs by object ==='
$byObj = @{}
foreach ($s in $speechKeep) { $o = ($s -split ' \(')[1].TrimEnd(')'); $byObj[$o] = 1 + [int]$byObj[$o] }
$byObj.GetEnumerator() | Sort-Object Name | ForEach-Object { '{0}`t{1}' -f $_.Key, $_.Value }
