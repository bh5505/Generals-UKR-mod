# AD7-remaining.ps1 - authoritative list of what is still duplicate/blank after this batch.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

$lines=[System.IO.File]::ReadAllLines($ini,[System.Text.Encoding]::UTF8)
$cur=$null; $cells=@()
for($i=0;$i -lt $lines.Count;$i++){
  if($lines[$i] -match '^\s*MappedImage\s+(\S+)'){ $cur=@{N=$matches[1];L=0;T=0;R=0;B=0;Tex='';TW=0;TH=0;Line=$i+1} }
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){ $cur.Tex=$matches[1] }
    if($lines[$i] -match '^\s*TextureWidth\s*=\s*(\d+)'){ $cur.TW=[int]$matches[1] }
    if($lines[$i] -match '^\s*TextureHeight\s*=\s*(\d+)'){ $cur.TH=[int]$matches[1] }
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){ $cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4] }
    if($lines[$i] -match '^\s*End\s*$'){ $cells+=[pscustomobject]$cur; $cur=$null } } }

# ---- 1. THE TextureWidth AUDIT the ruling asked for, across ALL cells ----
'=== TextureWidth / TextureHeight vs ACTUAL FILE SIZE (all cells) ==='
'    the ruling asked for this audit after the Zelenskyy finding'
$fileHdr=@{}
$bad=0
foreach($cc in $cells){
  if($cc.Tex -notmatch '\.tga$'){ continue }
  if(-not $fileHdr.ContainsKey($cc.Tex)){
    $p=Join-Path $texDir $cc.Tex
    if(-not (Test-Path $p)){ $fileHdr[$cc.Tex]=$null; continue }
    $b=[System.IO.File]::ReadAllBytes($p)
    $fileHdr[$cc.Tex]=@( ([int]$b[12] -bor ([int]$b[13] -shl 8)), ([int]$b[14] -bor ([int]$b[15] -shl 8)) )
  }
  $h=$fileHdr[$cc.Tex]
  if(-not $h){ continue }
  if($cc.TW -ne $h[0] -or $cc.TH -ne $h[1]){
    $bad++
    '{0,-30} declared {1}x{2}  actual file {3}x{4}   [{5}]' -f $cc.N,$cc.TW,$cc.TH,$h[0],$h[1],$cc.Tex
  }
}
''
"   mismatched cells: $bad of $($cells.Count)"
if($bad -eq 0){ '   RESULT: PASS - every declared atlas size equals the file on disk' }
''

# ---- 2. remaining duplicate groups ----
'=== REMAINING WORK ==='
$groups = @(
  @{'n'='four infantry portraits'; 'cells'='UkrPortrait_Saper, UkrPortrait_Strilets, UkrPortrait_Diversant, UkrPortrait_TrophyTeam'; 'size'='120x96'},
  @{'n'='three artillery'; 'cells'='UkrSAArtillery, UkrSUScudLauncher, UkrSUScudStorm'; 'size'='60x48'},
  @{'n'='three drones'; 'cells'='UkrPortrait_Bober, UkrPortrait_ReconDrone, UkrPortrait_Liutyi'; 'size'='120x96'},
  @{'n'='four infantry cameos'; 'cells'='UkrSUHijacker, UkrSURebel, UkrSUSaboteur, UkrSUWorker'; 'size'='60x48'},
  @{'n'='four aircraft/drone cameos'; 'cells'='UkrSABattleDrone, UkrSAScout, UkrSASpGunship, UkrSUGPS01'; 'size'='60x48'},
  @{'n'='2x pairs'; 'cells'='UkrPortrait_AidDepot=UkrCap_aid_P, UkrPortrait_Barracks=UkrCap_kazarma_P, UkrSNMig=UkrSSMigArmor, UkrPortrait_ControlledMine=UkrPortrait_RebuildSite, UkrPortrait_Himars=UkrPortrait_HimarsMobile, UkrPortrait_Volunteer=UkrPortrait_Mobilisation, UkrSUHeadquarters=UkrSUPalace, ukr_sci_repair=ukr_act_repair'; 'size'='mixed'}
)
foreach($g in $groups){ '{0,-30} {1,-6} {2}' -f $g['n'], $g['size'], $g['cells'] }
''
'  plus 3 individually blank: UkrPortrait_ArmourPlant, UkrPortrait_VolunteerCentre, UkrSSScudStorm'
''
'  BATCH PLAN (batches of ~10 cells, deepest-value first):'
'    batch 2 : 4 infantry portraits (120x96) + 4 infantry cameos (60x48)          = 8'
'    batch 3 : 3 artillery + 3 drones + 4 aircraft/drone cameos                   = 10'
'    batch 4 : the 8 remaining 2x pairs (16 cells) + 3 blanks                      = 19'
