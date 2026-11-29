# BarracksTexSizes.ps1 - find + extract + measure all barracks-family base textures in TexturesZH.big
$ErrorActionPreference = 'Stop'
$big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\TexturesZH.big'
# W3D texture names -> big entry names (lowercase .dds)
$pairs = @(
 @('UTWall.tga','utwall.dds'),
 @('UTWall2.tga','utwall2.dds'),
 @('UTWall_N.tga','utwall_n.dds'),
 @('UTWall2_D.tga','utwall2_d.dds'),
 @('UTWallEG.tga','utwalleg.dds'),
 @('UTWallg_ES.tga','utwallg_es.dds'),
 @('UTWallg_S.tga','utwallg_s.dds'),
 @('UTWallg_RS.tga','utwallg_rs.dds'),
 @('UTSlab.tga','utslab.dds'),
 @('UTSlab_S.tga','utslab_s.dds'),
 @('UTSlab_F.tga','utslab_f.dds'),
 @('UBBarSlab.tga','ubbarsslab.dds'),
 @('UBBarSlab_S.tga','ubbarsslab_s.dds'),
 @('UBBarSlab_D.tga','ubbarsslab_d.dds'),
 @('UBBarSlab_E.tga','ubbarsslab_e.dds'),
 @('UBBarSlab_DS.tga','ubbarsslab_ds.dds'),
 @('UTCloth.tga','utcloth.dds'),
 @('UTCloth_S.tga','utcloth_s.dds'),
 @('UTCloth_E.tga','utcloth_e.dds'),
 @('UTCloth_ES.tga','utcloth_es.dds'),
 @('UTCloth2.tga','utcloth2.dds'),
 @('UTCloth2_D.tga','utcloth2_d.dds'),
 @('UTCloth2_S.tga','utcloth2_s.dds'),
 @('UTCloth2_DS.tga','utcloth2_ds.dds'),
 @('UTCloth3_S.tga','utcloth3_s.dds'),
 @('UTColumn.tga','utcolumn.dds'),
 @('UTColumn_D.tga','utcolumn_d.dds'),
 @('UTConcRoof.tga','utconcroof.dds'),
 @('UTConcRoof_D.tga','utconcroof_d.dds'),
 @('UTConcRoof_DS.tga','utconcroof_ds.dds'),
 @('UTConcRoof_S.tga','utconcroof_s.dds'),
 @('UTConcRoof2_DS.tga','utconcroof2_ds.dds'),
 @('UTConRoof5.tga','utconroof5.dds'),
 @('UTCrate.tga','utcrate.dds'),
 @('UTDoor.tga','utdoor.dds'),
 @('UTDoor_S.tga','utdoor_s.dds'),
 @('UTDoor_D.tga','utdoor_d.dds'),
 @('UTDrkWall.tga','utdrkwall.dds'),
 @('UTDrkWall_D.tga','utdrkwall_d.dds'),
 @('UTDrkWall_DS.tga','utdrkwall_ds.dds'),
 @('UTDrkWall_S.tga','utdrkwall_s.dds'),
 @('UTGold.tga','utgold.dds'),
 @('UTGold_D.tga','utgold_d.dds'),
 @('UTGold_E.tga','utgold_e.dds'),
 @('UTGold_S.tga','utgold_s.dds'),
 @('UTGrill.tga','utgrill.dds'),
 @('UTLilWall.tga','utlilwall.dds'),
 @('UTLilWall_D.tga','utlilwall_d.dds'),
 @('UTLilWall_ES.tga','utlilwall_es.dds'),
 @('UTLilWall_F.tga','utlilwall_f.dds'),
 @('UTLilWall_S.tga','utlilwall_s.dds'),
 @('UTMetRoof.tga','utmetroof.dds'),
 @('UTMetRoof_D.tga','utmetroof_d.dds'),
 @('UTMetRoof_DS.tga','utmetroof_ds.dds'),
 @('UTMetRoofA_DS.tga','utmetroofa_ds.dds'),
 @('UTRedMetal.tga','utredmetal.dds'),
 @('UTWoodStake.tga','utwoodstake.dds'),
 @('PMSandbags2.tga','pmsandbags2.dds'),
 @('PMSandbags2_D.tga','pmsandbags2_d.dds'),
 @('PMSandbags2_s.tga','pmsandbags2_s.dds'),
 @('PMSandbags2_ds.tga','pmsandbags2_ds.dds'),
 @('PMBarbwire2.tga','pmbarbwire2.dds'),
 @('CBDamageBits01.tga','cbdamagebits01.dds'),
 @('CBMogWell01.tga','cbmowell01.dds'),
 @('CBScaff03.tga','cbscaff03.dds'),
 @('CBScaff03_S.tga','cbscaff03_s.dds'),
 @('Housecolor Khan_d.tga','housecolor khan_d.dds'),
 @('LAKEDUSK.tga','lakedusk.dds'),
 @('SnowTmplt.tga','snowtmtpl.dds'),
 @('Coplight4.tga','coplight4.dds'),
 @('Lightbeam.tga','lightbeam.dds'),
 @('AAMetalWall_E.tga','aametalwall_e.dds'),
 @('wirey.tga','wirey.dds'),
 @('wirey1.tga','wirey1.dds'),
 @('wirey2.tga','wirey2.dds')
)
$dds = $pairs | ForEach-Object { $_[1] }
# list which exist in the big
$alt = (($dds | ForEach-Object { [regex]::Escape($_) }) -join '|')
$list = & (Join-Path $PSScriptRoot 'BigGrep.ps1') -Big $big -Pattern ("(" + $alt + ")") 2>&1
Write-Host "grep output lines: $($list.Count)"
$found = @{}
foreach ($l in $list) {
  if ($l -match '^(Art\\Textures\\[^\s]+)\s+off=(\d+)\s+size=\s*(\d+)') { $found[$matches[1].ToLower()] = [int]$matches[3] }
}
"exists in big: $($found.Count) of $($dds.Count)"
# extract existing ones
$existing = $dds | Where-Object { $found.ContainsKey("Art\Textures\$_".ToLower()) }
if ($existing.Count -gt 0) {
  & (Join-Path $PSScriptRoot 'BigExtract.ps1') -BigPath $big -OutDir 'C:\Users\libby\Default Project\mod\work\txbarracks' -Only $existing 2>&1 | Select-Object -Last 1
}
# measure
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$dir = 'C:\Users\libby\Default Project\mod\work\txbarracks\Art\Textures'
"--- sizes (game DDS: W@16 H@12):"
foreach ($p in $pairs) {
  $n = $p[0]; $d = $p[1]
  $f = Join-Path $dir $d
  if (Test-Path $f) {
    $h = ReadDds $f
    "{0,-24} -> {1,-22} {2,3}x{3,-3} {4,-4} {5,8} B" -f $n, $d, $h.W, $h.H, $h.Cc, (Get-Item $f).Length
  } else {
    "{0,-24} -> {1,-22} MISSING IN BASE BIG" -f $n, $d
  }
}
