# retail-mix.ps1 -- read retail AudioEvent mixing attributes for events we cloned.
param([string]$VoiceIni = "C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\Voice.ini")
$want = @('RebelVoiceSelect','RebelVoiceMove','RebelVoiceAttack','RebelVoiceFear','RebelVoiceGarrison',
          'WorkerVoiceSelect','WorkerVoiceMove','WorkerVoiceBuildComplete','WorkerVoiceCreate',
          'QuadCannonVoiceSelect','QuadCannonVoiceAttack','QuadCannonVoiceAttackAir',
          'ScudLauncherVoiceAttack','ScudLauncherVoiceSelect','RaptorVoiceSelect','MigVoiceSelect',
          'TerroristVoiceSelect','TerroristVoiceAttack','BlackLotusVoiceSelect','BlackLotusVoiceMove',
          'StingerSiteSelect','StingerSoldierVoiceSelect','TechnicalVoiceSelect','AngryMobVoiceSelect',
          'SaboteurVoiceSelect','HijackerVoiceSelect','CrusaderTankVoiceSelect','MarauderTankVoiceSelect',
          'ScorpionTankVoiceSelect','BombTruckVoiceSelect')
$c = Get-Content $VoiceIni
$cur = $null
$out = @{}
foreach ($l in $c) {
  if ($l -match '^AudioEvent\s+(\S+)') { $cur = $Matches[1]; if ($want -contains $cur) { $out[$cur] = @{ Vol=''; MinVol=''; Pri=''; Type=''; Limit=''; Pitch='' } }; continue }
  if ($null -ne $cur -and $out.ContainsKey($cur)) {
    if ($l -match '^\s*Volume\s*=?\s*(\d+)')      { $out[$cur].Vol    = $Matches[1] }
    elseif ($l -match '^\s*MinVolume\s*=?\s*(\d+)') { $out[$cur].MinVol = $Matches[1] }
    elseif ($l -match '^\s*Priority\s*=?\s*(\S+)')  { $out[$cur].Pri    = $Matches[1] }
    elseif ($l -match '^\s*Type\s*=?\s*(.+)$')      { $out[$cur].Type   = $Matches[1].Trim() }
    elseif ($l -match '^\s*Limit\s*=?\s*(\d+)')     { $out[$cur].Limit  = $Matches[1] }
    elseif ($l -match '^\s*PitchShift\s*=?\s*(.+)$'){ $out[$cur].Pitch  = $Matches[1].Trim() }
    if ($l -match '^End') { $cur = $null }
  }
}
"EVENT`tVOLUME`tMINVOL`tPRIORITY`tTYPE`tLIMIT`tPITCH" | Write-Output
foreach ($k in ($out.Keys | Sort-Object)) {
  "$k`t$($out[$k].Vol)`t$($out[$k].MinVol)`t$($out[$k].Pri)`t$($out[$k].Type)`t$($out[$k].Limit)`t$($out[$k].Pitch)"
}
