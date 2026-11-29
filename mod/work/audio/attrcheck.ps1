# attrcheck.ps1 - for each set, find the retail base objects that reference it
$dir = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Object'
$sets = @('TerroristVoiceSelect','BlackLotusVoiceSelect','TroopCrawlerVoiceSelect','CommandCenterGLASelect','BarracksGLASelect','WarFactoryGLASelect','SupplyCenterGLASelect','BlackMarketSelect','PalaceSelect','StingerSiteSelect','TunnelNetworkSelect','UndergroundGeneratorSelect','ScudStormSelect','PatriotBatterySelect','AirfieldUSASelect','WorkerVoiceSelect','RebelVoiceSelect','RPGTrooperVoiceSelect','AngryMobVoiceSelect','HijackerVoiceSelect','SaboteurVoiceSelect','ScorpionTankVoiceSelect','MarauderTankVoiceSelect','QuadCannonVoiceSelect','BombTruckVoiceSelect','TechnicalVoiceSelect','ScudLauncherVoiceSelect','CrusaderTankVoiceSelect','MigVoiceSelect')
foreach ($s in $sets) {
  $hits = Get-ChildItem $dir -Filter *.ini | ForEach-Object {
    $f = $_.FullName
    $m = Select-String -Path $f -Pattern ('=\s*' + $s + '\b') -SimpleMatch:$false | Select-Object -First 1
    if ($m) { $obj = $null
      # find owning Object block
      $lines = Get-Content $f
      for ($i = $m.LineNumber - 1; $i -ge 0; $i--) { if ($lines[$i] -match '^Object\s+(\S+)') { $obj = $Matches[1]; break } }
      '{0}`t{1}`t{2}' -f $s, (Split-Path $f -Leaf), $obj
    }
  }
  $hits | Select-Object -First 2
}
