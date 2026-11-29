# BarracksBuild.ps1 - build UKR barracks W3D files from base sources
# Day:  UBBarracks_f.W3D  (detailed 450-tri barracks)  -> UKRbarracks.w3d   (HLOD UKRBARRACKS)
# Rubble: UBBarracks_RS.W3D (287-tri rubble)           -> UKRBarracks_E.w3d (HLOD UKRBARRACKS_E)
$ErrorActionPreference = 'Stop'
$tools = 'C:\Users\libby\Default Project\tools'
$src = 'C:\Users\libby\Default Project\mod\work\w3dextract2\Art\W3D'
$out = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
$work = 'C:\Users\libby\Default Project\mod\work\ukw3d'
if (-not (Test-Path $work)) { New-Item -ItemType Directory -Path $work | Out-Null }
if (-not (Test-Path $out)) { New-Item -ItemType Directory -Path $out | Out-Null }

function Tsv([string[]]$rows, [string]$path) {
  [System.IO.File]::WriteAllLines($path, $rows, (New-Object System.Text.UTF8Encoding($false)))
}

# ---------------- DAY ----------------
$meshDay = @{
  'UBBARRACKS'='UKRBARRACKSBODY'; 'DECOY'='UKRDECOY'
  'TARP01'='UKRTARP01'; 'TARP02'='UKRTARP02'; 'TARP03'='UKRTARP03'; 'TARP04'='UKRTARP04'; 'TARP05'='UKRTARP05'; 'TARP06'='UKRTARP06'
  'FLOWTARP01'='UKRFLOWTARP01'; 'FLOWTARP02'='UKRFLOWTARP02'; 'FLOWTARP03'='UKRFLOWTARP03'; 'FLOWTARP04'='UKRFLOWTARP04'
  'POLE02'='UKRPOLE02'; 'POLE03'='UKRPOLE03'; 'POLE04'='UKRPOLE04'; 'POLE05'='UKRPOLE05'
  'WELL'='UKRWELL'; 'DOME'='UKRDOME'; 'HOUSECOLOR01'='UKRHOUSECOLOR01'
}
# NOTE: this PS build collapses @('lit' + 'lit', ...) array literals into one joined string
# (documented in ModGen.ps1). Build TSV rows from a plain-literal pair list in a loop instead.
$tab = [string][char]9
$pivotLine = 'UBBARRACKS' + $tab + 'UKRBARRACKS'
Tsv @($pivotLine) (Join-Path $work 'pivot.tsv')
$dayPairs = @('CBMogWell01.tga','UKR_CBMOWELL01.tga','Housecolor Khan_d.tga','UKR_HOUSECOLOR_KHAN_D.tga','LAKEDUSK.tga','UKR_LAKEDUSK.tga','UBBarSlab.tga','UKR_UBBARSSLAB.tga','UTCloth.tga','UKR_UTCLOTH.tga','UTCloth2.tga','UKR_UTCLOTH2.tga','UTCloth2_D.tga','UKR_UTCLOTH2_D.tga','UTColumn.tga','UKR_UTCOLUMN.tga','UTConcRoof.tga','UKR_UTCONCROOF.tga','UTCrate.tga','UKR_UTCRATE.tga','UTDoor.tga','UKR_UTDOOR.tga','UTDrkWall.tga','UKR_UTDRKWALL.tga','UTGold.tga','UKR_UTGOLD.tga','UTGrill.tga','UKR_UTGRILL.tga','UTLilWall.tga','UKR_UTLILWALL.tga','UTMetRoof.tga','UKR_UTMETROOF.tga','UTRedMetal.tga','UKR_UTREDMETAL.tga','UTSlab.tga','UKR_UTSLAB.tga','UTWall.tga','UKR_UTWALL.tga','UTWall2.tga','UKR_UTWALL2.tga','UTWoodStake.tga','UKR_UTWOODSTAKE.tga','wirey.tga','UKR_WIREY.tga','wirey1.tga','UKR_WIREY1.tga','wirey2.tga','UKR_WIREY2.tga')
$texDay = @()
for ($i = 0; $i -lt $dayPairs.Count; $i += 2) { $texDay += $dayPairs[$i] + $tab + $dayPairs[$i+1] }
Tsv $texDay (Join-Path $work 'texday.tsv')

$day1 = Join-Path $work 'UKRbarracks.p1.w3d'
$dayf = Join-Path $out 'UKRbarracks.w3d'
Tsv ($meshDay.GetEnumerator() | ForEach-Object { $_.Key + "`t" + $_.Value }) (Join-Path $work 'meshday.tsv')
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DPatch.ps1" -Src (Join-Path $src 'UBBarracks_f.W3D') -Dst $day1 -OldModel 'UBBARRACKS_F' -NewModel 'UKRBARRACKS' -MeshMapFile (Join-Path $work 'meshday.tsv') -PivotMapFile (Join-Path $work 'pivot.tsv') 2>&1 | Out-String
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DRebuild.ps1" -Src $day1 -Dst $dayf -MapFile (Join-Path $work 'texday.tsv') 2>&1 | Out-String

# ---------------- RUBBLE ----------------
$meshRub = @{
  'UBBARRACKS'='UKRBARRACKSBODY'; 'OBJECT01'='UKROBJECT01'; 'OBJECT01X'='UKROBJECT01X'
  'POLE01'='UKRPOLE01'; 'CLOTH03'='UKRCLOTH03'; 'RUBBLE01'='UKRRUBBLE01'; 'DOME'='UKRDOME'
}
$rubPairs = @('AAMetalWall_E.tga','UKR_AAMETALWALL_E.tga','LAKEDUSK.tga','UKR_LAKEDUSK.tga','UTCloth_E.tga','UKR_UTCLOTH_E.tga','UTCloth2_D.tga','UKR_UTCLOTH2_D.tga','UTConcRoof_DS.tga','UKR_UTCONCROOF_DS.tga','UTCrate.tga','UKR_UTCRATE.tga','UTDoor.tga','UKR_UTDOOR.tga','UTDrkWall_DS.tga','UKR_UTDRKWALL_DS.tga','UTGold.tga','UKR_UTGOLD.tga','UTLilWall_ES.tga','UKR_UTLILWALL_ES.tga','UTMetRoof_DS.tga','UKR_UTMETROOF_DS.tga','UTRedMetal.tga','UKR_UTREDMETAL.tga','UTWallg_RS.tga','UKR_UTWALLG_RS.tga','UTWoodStake.tga','UKR_UTWOODSTAKE.tga')
$texRub = @()
for ($i = 0; $i -lt $rubPairs.Count; $i += 2) { $texRub += $rubPairs[$i] + $tab + $rubPairs[$i+1] }
Tsv $texRub (Join-Path $work 'texrub.tsv')

$rub1 = Join-Path $work 'UKRBarracks_E.p1.w3d'
$rubf = Join-Path $out 'UKRBarracks_E.w3d'
Tsv ($meshRub.GetEnumerator() | ForEach-Object { $_.Key + "`t" + $_.Value }) (Join-Path $work 'meshrub.tsv')
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DPatch.ps1" -Src (Join-Path $src 'UBBarracks_RS.W3D') -Dst $rub1 -OldModel 'UBBARRACKS_RS' -NewModel 'UKRBARRACKS_E' -MeshMapFile (Join-Path $work 'meshrub.tsv') -PivotMapFile (Join-Path $work 'pivot.tsv') 2>&1 | Out-String
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DRebuild.ps1" -Src $rub1 -Dst $rubf -MapFile (Join-Path $work 'texrub.tsv') 2>&1 | Out-String

# ---------------- VERIFY ----------------
'=== VERIFY UKRbarracks.w3d ==='
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DTopDump.ps1" -Path $dayf 2>&1 | Select-String 'HIER|ANIM|HLOD' | ForEach-Object { $_.Line } | Out-String -Width 200
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DSubDump.ps1" -Path $dayf 2>&1 | Out-String -Width 120
'=== VERIFY UKRBarracks_E.w3d ==='
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DTopDump.ps1" -Path $rubf 2>&1 | Select-String 'HIER|ANIM|HLOD' | ForEach-Object { $_.Line } | Out-String -Width 200
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DSubDump.ps1" -Path $rubf 2>&1 | Out-String -Width 120
'=== leftover base-name scan (expect 0 UBBARRACKS/UBBarracks_F/RS hits, only UKR) ==='
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DNameScan.ps1" -Path $dayf -Names 'UBBARRACKS','UKRBARRACKS' 2>&1 | Select-String 'total|HLOD_HDR|HIER_HDR|ANIM_HDR|MESH_HDR3' | ForEach-Object { $_.Line } | Out-String -Width 160
powershell -NoProfile -ExecutionPolicy Bypass -File "$tools\W3DNameScan.ps1" -Path $rubf -Names 'UBBARRACKS','UKRBARRACKS' 2>&1 | Select-String 'total|HLOD_HDR|HIER_HDR|ANIM_HDR|MESH_HDR3' | ForEach-Object { $_.Line } | Out-String -Width 160
'=== sizes ==='
Get-ChildItem $out -Filter 'UKRbarracks*' -File | ForEach-Object { "{0,-22} {1,10}" -f $_.Name, $_.Length } | Out-String -Width 60
