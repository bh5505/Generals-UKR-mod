# BuildBkx.ps1 - build UKRBKX.w3d: a texture-only Ukrainian rework of the shipped UKRbarracks.w3d.
#
# Scope discipline:
#   * reads  mod\uk\Art\W3D\UKRbarracks.w3d  (NEVER writes it)
#   * writes mod\uk\Art\W3D\UKRBKX.w3d       (the only new model)
#   * all mesh names re-tagged K1*, so the mesh-prototype registry (global, first-wins)
#     cannot serve UKRBARRACKS geometry+texture lists to UKRBKX or vice versa.
#   * every texture slot remapped to ukr_bkx_*; nothing shared is repainted.
#   * pivots are intentionally NOT renamed: SMOKE01/02 and EXITSTART/END are referenced by
#     FX and exit-bone wiring, and the hierarchy is uniquely ours so there is no collision.
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$Work    = 'C:\Users\libby\Default Project\mod\work\ukw3d'
)
$ErrorActionPreference = 'Stop'
$src = Join-Path $ShipDir 'UKRbarracks.w3d'
$dst = Join-Path $ShipDir 'UKRBKX.w3d'
$p1  = Join-Path $Work 'UKRBKX.p1.w3d'
if (-not (Test-Path $src)) { throw "missing source: $src" }

# ---------------- mesh tags: every mesh gets K1.. prefix (<=15 chars) ----------------
$tab = [string][char]9
$meshPairs = @(
  'UKRBARRACKSBODY','K1BODY',
  'UKRDOME','K1DOME',
  'UKRWELL','K1WELL',
  'UKRDECOY','K1DECOY',
  'UKRHOUSECOLOR01','K1HOUSECOLOR01',
  'UKRTARP01','K1TARP01',
  'UKRTARP02','K1TARP02',
  'UKRTARP03','K1TARP03',
  'UKRTARP04','K1TARP04',
  'UKRTARP05','K1TARP05',
  'UKRTARP06','K1TARP06',
  'UKRFLOWTARP01','K1FLOWTARP01',
  'UKRFLOWTARP02','K1FLOWTARP02',
  'UKRFLOWTARP03','K1FLOWTARP03',
  'UKRFLOWTARP04','K1FLOWTARP04',
  'UKRPOLE02','K1POLE02',
  'UKRPOLE03','K1POLE03',
  'UKRPOLE04','K1POLE04',
  'UKRPOLE05','K1POLE05'
)
$meshRows = @()
for ($i = 0; $i -lt $meshPairs.Count; $i += 2) {
  $old = $meshPairs[$i]; $new = $meshPairs[$i + 1]
  if ($new.Length -gt 15) { throw "mesh name too long: $new" }
  $meshRows += ($old + $tab + $new)
}
$meshFile = Join-Path $Work 'bkx-mesh.tsv'
[System.IO.File]::WriteAllLines($meshFile, $meshRows, (New-Object System.Text.UTF8Encoding($false)))

# ---------------- texture map: slot -> authored ukr_bkx_* ----------------
# rationale for each assignment is in UKRBKX-ASSIGNMENTS.md
$texPairs = @(
  'UKR_UTDRKWALL.tga','UKR_BKX_WHITEWASH_SHADE.tga',
  'UKR_UTWALL.tga','UKR_BKX_WHITEWASH.tga',
  'UKR_UTWALL2.tga','UKR_BKX_GABLE.tga',
  'UKR_UBBARSSLAB.tga','UKR_BKX_SLAB.tga',
  'UKR_UTSLAB.tga','UKR_BKX_SLAB.tga',
  'UKR_UTWOODSTAKE.tga','UKR_BKX_TIMBER.tga',
  'UKR_UTCOLUMN.tga','UKR_BKX_VYSHYVANKA.tga',
  'UKR_UTCLOTH2.tga','UKR_BKX_CANVAS.tga',
  'UKR_UTREDMETAL.tga','UKR_BKX_SANDBAG.tga',
  'UKR_UTCRATE.tga','UKR_BKX_PLYWOOD.tga',
  'UKR_UTLILWALL.tga','UKR_BKX_WHITEWASH.tga',
  'UKR_UTMETROOF.tga','UKR_BKX_ROOF.tga',
  'UKR_UTDOOR.tga','UKR_BKX_DOOR.tga',
  'UKR_UTCONCROOF.tga','UKR_BKX_ROOF.tga',
  'UKR_UTGRILL.tga','UKR_BKX_SHUTTER.tga',
  'UKR_UTGOLD.tga','UKR_BKX_DOMECAP.tga',
  'UKR_LAKEDUSK.tga','UKR_BKX_WELLWATER.tga',
  'UKR_CBMOWELL01.tga','UKR_BKX_TIMBER.tga',
  'UKR_HOUSECOLOR_KHAN_D.tga','UKR_BKX_BLUETRIM.tga',
  'UKR_WIREY.tga','UKR_BKX_CAMONET.tga',
  'UKR_WIREY1.tga','UKR_BKX_CAMONET_1.tga',
  'UKR_WIREY2.tga','UKR_BKX_CAMONET_2.tga',
  'UKR_UTCLOTH.tga','UKR_BKX_CANVAS.tga',
  'UKR_UTCLOTH2_D.tga','UKR_BKX_CANVAS_D.tga'
)
$texRows = @()
for ($i = 0; $i -lt $texPairs.Count; $i += 2) { $texRows += ($texPairs[$i] + $tab + $texPairs[$i + 1]) }
$texFile = Join-Path $Work 'bkx-tex.tsv'
[System.IO.File]::WriteAllLines($texFile, $texRows, (New-Object System.Text.UTF8Encoding($false)))

# ---------------- step 1: identity + mesh rename ----------------
'=== step 1: W3DPatch identity + mesh tags ==='
$out1 = & powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\W3DPatch.ps1' `
  -Src $src -Dst $p1 -OldModel 'UKRBARRACKS' -NewModel 'UKRBKX' -MeshMapFile $meshFile 2>&1 | Out-String
$out1.Trim()
if ($out1 -notmatch 'hier=(\d+) anim=(\d+) HLOD=(\d+) containers=(\d+) meshes=(\d+)') { throw "W3DPatch output not understood: $out1" }
$hierN = [int]$matches[1]; $animN = [int]$matches[2]; $hlodN = [int]$matches[3]; $contN = [int]$matches[4]; $meshN = [int]$matches[5]
"  assert: hier=$hierN anim=$animN hlod=$hlodN container=$contN mesh=$meshN"
if ($hierN -lt 1) { throw 'hierarchy name was not renamed' }
if ($hlodN -lt 2) { throw "HLOD name/hierarchy not both renamed ($hlodN)" }
if ($meshN -ne ($meshPairs.Count / 2)) { throw "mesh rename count $meshN != $($meshPairs.Count/2)" }
if ($contN -ne ($meshPairs.Count / 2)) { throw "container rename count $contN != $($meshPairs.Count/2)" }

# ---------------- step 2: re-dot sub-objects (W3DPatch leaves them bare) ----------------
'=== step 2: re-dot HLOD sub-objects onto the new model name ==='
$redot = Join-Path $Work 'bkx-redot.ps1'
@'
param([string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([int]$o) { $d=$script:b; return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function SN([int]$o, [int]$n) { $d=$script:b; $e=$o; while($e -lt ($o+$n) -and $d[$e] -ne 0){$e++}; return [System.Text.Encoding]::ASCII.GetString($d,$o,$e-$o) }
$script:hlod = ''
$script:n = 0
function FindH([int]$s,[int]$e){ $p=$s; while($p+8 -le $e){ $cid=U32 $p;$raw=U32 ($p+4);$size=$raw -band 0x7FFFFFFF;$d=$p+8
  if($size -le 0){break}; if(($d+$size) -gt $e){break}
  if($cid -eq 0x701 -and $size -ge 40){ $script:hlod = SN ($d+8) 16 }
  elseif($raw -band 0x80000000){ FindH $d ($d+$size) }
  $p=$d+$size } }
FindH 0 $b.Length
if(-not $script:hlod){ throw 'no HLOD header' }
function PatchS([int]$s,[int]$e){ $p=$s; while($p+8 -le $e){ $cid=U32 $p;$raw=U32 ($p+4);$size=$raw -band 0x7FFFFFFF;$d=$p+8
  if($size -le 0){break}; if(($d+$size) -gt $e){break}
  if($cid -eq 0x704 -and $size -ge 36){
    $cur = SN ($d+4) 32
    $mesh = $cur
    $dot = $cur.IndexOf('.')
    if($dot -ge 0){ $mesh = $cur.Substring($dot+1) }
    $new = $script:hlod + '.' + $mesh
    if($new.Length -gt 31){ throw "sub too long: $new" }
    for($k=0;$k -lt 32;$k++){ $script:b[$d+4+$k] = 0 }
    $nb = [System.Text.Encoding]::ASCII.GetBytes($new)
    [Array]::Copy($nb,0,$script:b,$d+4,$nb.Length)
    $script:n++
  }
  elseif($raw -band 0x80000000){ PatchS $d ($d+$size) }
  $p=$d+$size } }
PatchS 0 $b.Length
[System.IO.File]::WriteAllBytes($Path, $b)
"OK hlod=$($script:hlod) subs-redotted=$($script:n)"
'@ | Set-Content -Path $redot -Encoding ASCII
$out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $redot -Path $p1 2>&1 | Out-String
$out2.Trim()
if ($out2 -notmatch 'subs-redotted=(\d+)') { throw "re-dot failed: $out2" }
$subN = [int]$matches[1]
if ($subN -ne 19) { throw "expected 19 sub-objects re-dotted, got $subN" }

# ---------------- step 3: texture remap ----------------
'=== step 3: W3DRebuild texture remap ==='
$out3 = & powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\W3DRebuild.ps1' `
  -Src $p1 -Dst $dst -MapFile $texFile 2>&1 | Out-String
$out3.Trim()
if ($out3 -notmatch 'textures renamed: (\d+)') { throw "W3DRebuild failed: $out3" }
$texN = [int]$matches[1]
"  textures renamed: $texN"
if ($texN -lt 25) { throw "expected >=25 texture slots remapped, got $texN" }

''
"built: $dst  ($((Get-Item $dst).Length) bytes)"
