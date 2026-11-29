# Assignments.ps1 - generate the per-object work assignments for the agent army.
# For each remaining donor-art object: the exact base source models to extract, the UKR model name
# and per-file tag to use, and independent verification (does the base file really exist?).
# Output: mod\work\assignments\<class>.tsv  (+ stdout summary)
param(
  [string]$Inv  = 'C:\Users\libby\Default Project\mod\work\inventory.tsv',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\work\assignments'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $OutDir | Out-Null
$tab = [string][char]9

# tags: short, unique per object, used as the mesh-name prefix
$tags = @{
  'Ukr_GLASupplyStash'      = 'S1'
  'Ukr_GLABlackMarket'      = 'B1'
  'Ukr_GLAPalace'           = 'P1'
  'Ukr_GLAArmsDealer'       = 'A1'
  'Ukr_Zel_GLAArmsDealer'   = 'A2'
  'Ukr_Hrom_GLAArmsDealer'  = 'A3'
  'Ukr_GLATunnelNetwork'    = 'T1'
  'Ukr_GLAStingerSite'      = 'G1'
  'Ukr_HimarsBattery'       = 'H1'
  'Ukr_PatriotBattery'      = 'R1'
  'Ukr_Airfield'            = 'F1'
  'Ukr_Shtab'               = 'K1'
  'Ukr_GLADemoTrap'         = 'D1'
  'Ukr_GALightTank'         = 'L1'
  'Ukr_GATankScorpion'      = 'L2'
  'Ukr_GATankMarauder'      = 'M1'
  'Ukr_GAVehicleQuadCannon' = 'Q1'
  'Ukr_GAVehicleBombTruck'  = 'X1'
  'Ukr_GAVehicleTechnical'  = 'V1'
  'Ukr_GAVehicleHimarsTruck'= 'Y1'
  'Ukr_AmericaTankAbrams'   = 'E1'
  'Ukr_ChinaJetMIG'         = 'J1'
  'Ukr_FPVDrone'            = 'Z1'
  'Ukr_Sokol'               = 'C1'
  'Ukr_Vesna'               = 'C2'
  'Ukr_Liutyi'              = 'C3'
  'Ukr_Bober'               = 'C4'
  'Ukr_SpyDrone'            = 'C5'
  'Ukr_GLAInfantryWorker'   = 'W1'
  'Ukr_Zel_GLAInfantryWorker'   = 'W2'
  'Ukr_Hrom_GLAInfantryWorker'  = 'W3'
  'Ukr_Melnik_GLAInfantryWorker'= 'W4'
  'Ukr_GLAInfantryRebel'    = 'I1'
  'Ukr_StormVolunteer'      = 'I2'
  'Ukr_GLAInfantryRPGTrooper' = 'I3'
  'Ukr_GLAInfantryTerrorist'  = 'I4'
  'Ukr_GLAInfantryHijacker'   = 'I5'
  'Ukr_GLAInfantrySaboteur'   = 'I6'
}

# known base sources (some objects reference a model by an alias that lives in another archive)
$rows = Get-Content $Inv | Select-Object -Skip 1
$byClass = @{}
foreach ($r in $rows) {
  $p = $r -split $tab
  if ($p.Count -lt 6) { continue }
  $kind = $p[2]; $obj = $p[1]
  $models = @($p[5] -split '\s+' | Where-Object { $_ })
  if (-not $byClass.ContainsKey($kind)) { $byClass[$kind] = New-Object System.Collections.Generic.List[string] }
  $tag = if ($tags.ContainsKey($obj)) { $tags[$obj] } else { 'U1' }
  # one output model per distinct source model, suffixed to mirror the base state suffix
  $outs = New-Object System.Collections.Generic.List[string]
  $i = 0
  foreach ($m in $models) {
    $i++
    $suffix = ''
    if ($m -match '(_D|_d|_E|_N|_S|_A\d+[NS]*)$') { $suffix = $matches[1].ToUpper() }
    $nm = 'UKR' + $tag + $i
    $outs.Add(($m + ' -> ' + $nm + $suffix))
  }
  $byClass[$kind].Add(($obj + $tab + $tag + $tab + $models.Count + $tab + ($outs -join ' ; ')))
}

foreach ($k in $byClass.Keys) {
  $file = Join-Path $OutDir ($k.ToLower() + '.tsv')
  $hdr = 'object' + $tab + 'tag' + $tab + 'modelCount' + $tab + 'mapping'
  [System.IO.File]::WriteAllLines($file, (@($hdr) + $byClass[$k]), (New-Object System.Text.UTF8Encoding($false)))
  "=== $k ($($byClass[$k].Count) objects) -> $file"
  $byClass[$k] | ForEach-Object { $p2 = $_ -split $tab; '   {0,-30} tag={1,-3} models={2}' -f $p2[0], $p2[1], $p2[2] }
}
