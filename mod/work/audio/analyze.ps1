# analyze.ps1 - classify census-refs.tsv values by faction branding
$refs = Import-Csv 'C:\Users\libby\Default Project\mod\work\audio\census-refs.tsv' -Delimiter "`t" -Header obj,scope,field,val

# GLA unit/building names + faction prefixes (case-insensitive match on event name)
$glaPattern = 'GLA|Rebel|Terrorist|Hijacker|RPGTrooper|AngryMob|Scorpion|Marauder|QuadCannon|Technical|BombTruck|Scud|Worker|BlackLotus|BlackMarket|Palace|Stinger|TunnelNetwork|TunnelDefender|Saboteur|SupplyCenter|UndergroundGenerator|WarFactory|Barracks|CommandCenter|Jarmen|CombatBike|Toxin|RocketBuggy|BattleBus|Buggy|Demo|TroopCrawler|Poison|Hijack| salvage|Salvage'
$usaPattern = 'USA|America|Ranger|Crusader|Humvee|Avenger|Tomahawk|Paladin|Patriot|Aurora|Raptor|Comanche|Pilot|Colonel|Dozer|SupplyDrop|StrategyCenter|Airfield|Leech|SpyDrone|Flashbang|MissileDefender|Pathfinder|Ambulance|Sentry|FireBase| pow|Pow'
$chnPattern = 'China|Chi_|MiG|Mig|BattleMaster|Overlord|Battlemaster|DragonTank|Gattling|Nuke|Inferno|TroopCrawler|RedGuard|TankHunter|Hack|Lotus|ECM|Bunker|Speaker|Propaganda|BarracksChina|WarFactoryChina|CommandCenterChina|Nuclear'

$cls = {
  param($v)
  if ($v -eq 'NoSound') { return 'SILENT' }
  if ($v -match 'Load_GLA|Score_GLA') { return 'MUSIC' }
  if ($v -match $usaPattern) { return 'USA' }
  if ($v -match $chnPattern) { return 'CHINA' }
  if ($v -match $glaPattern) { return 'GLA' }
  return 'NEUTRAL?'
}

$classified = foreach ($r in $refs) {
  $c = & $cls $r.val
  [pscustomobject]@{ obj = $r.obj; scope = $r.scope; field = $r.field; val = $r.val; cls = $c }
}
$classified | Export-Csv 'C:\Users\libby\Default Project\mod\work\audio\census-classified.tsv' -Delimiter "`t" -NoTypeInformation

'=== per-class totals (references) ==='
$classified | Group-Object cls | Sort-Object Count -Descending | ForEach-Object { '{0}`t{1}' -f $_.Name, $_.Count }
''
'=== distinct event names per class ==='
$classified | Group-Object val | ForEach-Object {
  $c = $_.Group[0].cls
  [pscustomobject]@{ val = $_.Name; cls = $c; refs = $_.Count }
} | Group-Object cls | Sort-Object Count -Descending | ForEach-Object { '{0}`t{1}' -f $_.Name, $_.Count }
''
'=== NEUTRAL? names (need manual review) ==='
($classified | Group-Object val | ForEach-Object {
  $c = $_.Group[0].cls
  [pscustomobject]@{ val = $_.Name; cls = $c; refs = $_.Count }
}) | Where-Object { $_.cls -eq 'NEUTRAL?' } | Sort-Object val | ForEach-Object { '{0}`t{1}' -f $_.refs, $_.val }
''
'=== GLA names ==='
($classified | Group-Object val | ForEach-Object {
  $c = $_.Group[0].cls
  [pscustomobject]@{ val = $_.Name; cls = $c; refs = $_.Count }
}) | Where-Object { $_.cls -eq 'GLA' } | Sort-Object { -$_.refs } | ForEach-Object { '{0}`t{1}' -f $_.refs, $_.val }
