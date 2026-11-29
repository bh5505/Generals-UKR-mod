# regenerate both identity TSVs programmatically - exact column counts, no hand tabs
$rows1 = @(
  @('CmdCenter','Command Centre','UkrCmdHQ.w3d','','','','building',205,32,0.84,0.50,0),
  @('Saper','Worker (Saper)','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','infantry',210,15,0.94,0.62,0.05),
  @('Strilets','Rebel (Strilets)','UKRI1REBEL.w3d','','','','infantry',210,15,0.94,0.62,0.05),
  @('Hranatometnyk','RPG trooper','UKRI3RPG.w3d','','','','infantry',210,15,0.94,0.62,0.05),
  @('Pidryvnyk','Terrorist','UKRI4TERR.w3d','','','','infantry',215,18,0.90,0.66,0.05),
  @('Diversant','Saboteur','UKRI6SAB.w3d','','','','infantry',235,14,0.97,0.58,0.05),
  @('TrophyTeam','Hijacker','UKRI5HIJ.w3d','','','','infantry',210,15,0.94,0.62,0.05),
  @('Volunteer','Storm volunteer','UKRI2VOL.w3d','','','','infantry',265,15,0.94,0.62,0.05),
  @('Mobilisation','Angry mob','UKRI1REBEL.w3d','','','mod\uk\Art\W3D\UKRI2VOL.w3d@-7,0,0|mod\uk\Art\W3D\UKRI3RPG.w3d@7,0,2','infantry',210,15,0.94,0.62,0.05),
  @('Sokol','Sokol','UKRC1SOKOL.w3d','UIWRKR_SKL.W3D','','','infantry',260,13,0.94,0.62,0.05),
  @('Vesna','Vesna','UKRC2VESNA.w3d','NIHERO_SKL.W3D','','','infantry',210,15,0.94,0.62,0.05),
  @('IglaPost','Stinger site','UKRG11.w3d','','','','building',205,24,0.84,0.50,0),
  @('HimarsBattery','HIMARS battery','UKRH1SCUD_A1.w3d','','','','building',205,24,0.86,0.50,0),
  @('Barracks','Kazarma','UKRBARRACKS.w3d','','','','building',205,24,0.84,0.50,0),
  @('ArmourPlant','Arms dealer','UKRA1ARM.w3d','','','','building',205,24,0.84,0.50,0),
  @('AidDepot','Supply stash','UKRS1SUPPLY.w3d','','','','building',205,24,0.84,0.50,0),
  @('VolunteerCentre','Black market','UKRB1MKT.w3d','','','','building',205,24,0.84,0.50,0),
  @('OfficersHouse','Palace','UKRP1PAL.w3d','','','','building',230,24,0.84,0.50,0),
  @('Pidpillia','Tunnel network','UKRT11.w3d','','','','building',205,24,0.84,0.50,0),
  @('ControlledMine','Demo trap','UKRD11.w3d','','','','building',210,24,0.90,0.55,0.02),
  @('Airfield','Airfield','UKRF1AIR.w3d','','','','building',205,24,0.86,0.50,0),
  @('Patriot','Patriot battery','UKRR1PAT.w3d','','','','building',205,24,0.86,0.50,0),
  @('Shtab','Staff van','UKRK11.w3d','','','','vehicle',205,30,0.88,0.52,0),
  @('T72','Scorpion tank','UKRL2TANK.w3d','','UKRL2TANK.L2MISSLERACK01','','vehicle',205,30,0.88,0.52,0),
  @('TrophyTank','Marauder','UKRM1MAR.w3d','','UKRM1MAR.M1TURRETUP01 UKRM1MAR.M1TURRETUP02 UKRM1MAR.M1BARRELFX01','','vehicle',205,30,0.88,0.52,0),
  @('Pickup','Technical','UKRV1TECH.w3d','','','','vehicle',205,30,0.88,0.52,0),
  @('Shilka','Quad cannon','UKRQ1QUAD.w3d','','UKRQ1QUAD.Q1TURRETUP01 UKRQ1QUAD.Q1TURRETUP02 UKRQ1QUAD.Q1BARRELFX01 UKRQ1QUAD.Q1BARRELFX02 UKRQ1QUAD.Q1BARRELFX03 UKRQ1QUAD.Q1BARRELFX04','','vehicle',205,30,0.88,0.52,0),
  @('DemolitionTruck','Bomb truck','UKRX1BOMB.w3d','','UKRX1BOMB.X1BOMBLOAD02 UKRX1BOMB.X1BOMBLOAD03 UKRX1BOMB.X1BOMBLOAD04','','vehicle',205,30,0.88,0.52,0),
  @('HimarsMobile','HIMARS truck','UKRY1HIMARS.w3d','','','','vehicle',205,30,0.88,0.52,0),
  @('Abrams','Abrams','UKRE1LEO.w3d','','','','vehicle',205,30,0.88,0.52,0),
  @('T64','T-64 light tank','UKRL1TANK.w3d','','','','vehicle',240,28,0.88,0.52,0),
  @('MiG','MiG','UKRJ1MIG.w3d','','UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02','','air',200,26,0.88,0.52,0),
  @('FPV','FPV drone','UKRZ1SCOUT.w3d','','','','air',200,26,0.90,0.52,0),
  @('Bober','Bober drone','UKRC4SCOUT.w3d','','','','air',255,20,0.90,0.52,0),
  @('ReconDrone','Recon drone','UKRC5SPY.w3d','','','','air',200,26,0.90,0.52,0),
  @('Liutyi','Liutyi','UKRC3LIUTYI.w3d','','','','air',200,26,0.90,0.52,0),
  @('RebuildSite','Rebuild site','UKRHOLE.w3d','','','','building',205,24,0.86,0.50,0)
)
$hdr1 = @('id','label','model','skeleton','hide','extra','category','az','el','fill','horizon','bias')
$lines1 = @(($hdr1 -join "`t"))
foreach ($r in $rows1) { $lines1 += (($r | ForEach-Object { [string]$_ }) -join "`t") }
$lines1 | Set-Content 'mod\work\ui\B07-identities.tsv'
Write-Host ('identities: ' + $rows1.Count + ' rows')

$rows2 = @(
  @('ukr_sci_recon','UKRC5SPY.w3d','','','','cool',200,26,0.90,0.52,0),
  @('ukr_sci_repair','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',230,14,0.95,0.62,0.05),
  @('ukr_sci_fpv','UKRZ1SCOUT.w3d','','','','cool',210,24,0.90,0.52,0),
  @('ukr_sci_territorial','UKRI1REBEL.w3d','','','','dusk',215,15,0.94,0.62,0.05),
  @('ukr_sci_salvage','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',300,16,0.92,0.62,0.05),
  @('ukr_sci_motorpool','UKRV1TECH.w3d','','','','dusk',175,26,0.88,0.55,0),
  @('ukr_sci_relay','UKRK11.w3d','','','','dusk',220,26,0.85,0.55,0),
  @('ukr_sci_fibre','UKRK11.w3d','','','','dusk',320,18,0.90,0.55,0),
  @('ukr_sci_artillery','UKRY1HIMARS.w3d','','','','dusk',200,28,0.88,0.52,0),
  @('ukr_sci_spg','UKRY1HIMARS.w3d','','','','dusk',300,20,0.86,0.52,0),
  @('ukr_sci_ammo','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','','BOX','dusk',210,24,0.90,0.55,0.02),
  @('ukr_sci_armour','UKRV1TECH.w3d','','','','dusk',255,30,0.88,0.55,0),
  @('ukr_sci_ew','UKRK11.w3d','','','','dusk',260,22,0.87,0.55,0),
  @('ukr_sci_counterbattery','UKRQ1QUAD.w3d','','UKRQ1QUAD.Q1TURRETUP01 UKRQ1QUAD.Q1TURRETUP02 UKRQ1QUAD.Q1BARRELFX01 UKRQ1QUAD.Q1BARRELFX02 UKRQ1QUAD.Q1BARRELFX03 UKRQ1QUAD.Q1BARRELFX04','','dusk',205,28,0.88,0.52,0),
  @('ukr_sci_repair1','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',150,18,0.95,0.62,0.05),
  @('ukr_sci_repair2','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',345,12,0.90,0.62,0.05),
  @('ukr_sci_repair3','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',245,20,0.85,0.62,0.05),
  @('ukr_sci_himars','UKRH1SCUD_A1.w3d','','','','dusk',225,24,0.86,0.52,0),
  @('ukr_sci_air','UKRJ1MIG.w3d','','UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02','','cool',230,22,0.90,0.52,0),
  @('ukr_sci_deep2','UKRC3LIUTYI.w3d','','','','cool',220,24,0.90,0.52,0),
  @('ukr_sci_mobilise','UKRI2VOL.w3d','','','','dusk',200,15,0.94,0.62,0.05),
  @('ukr_upg_salvage','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','MINED_SKIN','','dusk',280,15,0.90,0.62,0.05),
  @('ukr_upg_ap','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','','BOX MINED_SKIN','dusk',220,26,0.90,0.55,0.02),
  @('ukr_upg_armour','UKRV1TECH.w3d','','','','dusk',285,32,0.86,0.55,0),
  @('ukr_upg_cbt','UKRQ1QUAD.w3d','','UKRQ1QUAD.Q1TURRETUP01 UKRQ1QUAD.Q1TURRETUP02 UKRQ1QUAD.Q1BARRELFX01 UKRQ1QUAD.Q1BARRELFX02 UKRQ1QUAD.Q1BARRELFX03 UKRQ1QUAD.Q1BARRELFX04','','dusk',300,22,0.88,0.52,0),
  @('ukr_upg_fibre','UKRK11.w3d','','','','dusk',150,30,0.84,0.55,0),
  @('ukr_upg_mig','UKRJ1MIG.w3d','','UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02','','cool',290,30,0.88,0.52,0),
  @('ukr_act_repair','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',95,19,0.88,0.62,0.05),
  @('ukr_unit_recon','UKRC5SPY.w3d','','','','cool',290,20,0.92,0.52,0),
  @('ukr_unit_fpv','UKRZ1SCOUT.w3d','','','','cool',320,18,0.94,0.52,0),
  @('ukr_upg2_coats','UKRW1WORKER.w3d','UIWRKR_SKL.W3D','BOX MINED_SKIN','','dusk',210,8,1.00,0.62,0.08),
  @('ukr_upg2_roofcages','UkrCmdHQEG.w3d','','','','dusk',205,24,0.86,0.50,0),
  @('ukr_upg2_netpaint','UKRI1REBEL.w3d','','','','dusk',280,15,0.94,0.62,0.05),
  @('ukr_upg2_vehiclecages','UKRV1TECH.w3d','','','','dusk',125,28,0.90,0.55,0)
)
$hdr2 = @('cell','model','skeleton','hide','extra','scene','az','el','fill','horizon','bias')
$lines2 = @(($hdr2 -join "`t"))
foreach ($r in $rows2) { $lines2 += (($r | ForEach-Object { [string]$_ }) -join "`t") }
$lines2 | Set-Content 'mod\work\ui\B07-sci-identities.tsv'
Write-Host ('sci/upg: ' + $rows2.Count + ' rows')
