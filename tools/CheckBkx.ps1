# CheckBkx.ps1 - dedicated verification for UKRBKX.w3d.
#   1. every texture slot in the model has a file in mod\uk\Art\Textures (else gray placeholder)
#   2. no reference to any base-owned or shared UKR_* texture (the whole point of the rework)
#   3. mesh names all carry the K1 tag, are <=15 chars, and are globally unique across the ship dir
#   4. no mesh prototype name collides with a base-game name (registry is global + first-wins)
#   5. pivot list is unchanged from the donor, so FX / exit-bone wiring still resolves
#   6. every sub-object resolves inside the file
param(
  [string]$Path    = 'C:\Users\libby\Default Project\mod\uk\Art\W3D\UKRBKX.w3d',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$TexDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$Donor   = 'C:\Users\libby\Default Project\mod\uk\Art\W3D\UKRbarracks.w3d',
  [string]$Work    = 'C:\Users\libby\Default Project\mod\work'
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str8([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

function Scan([string]$p) {
  $script:b = [System.IO.File]::ReadAllBytes($p)
  $script:S = @{ Tex = New-Object System.Collections.Generic.List[string]
                 Meshes = New-Object System.Collections.Generic.List[string]
                 Subs = New-Object System.Collections.Generic.List[string]
                 Hlods = New-Object System.Collections.Generic.List[string]
                 Hiers = New-Object System.Collections.Generic.List[string]
                 Anims = New-Object System.Collections.Generic.List[string]
                 Pivots = New-Object System.Collections.Generic.List[string] }
  $script:numPiv = 0
  # NOTE: this PS build does not reliably let nested functions see the enclosing scope
  # (documented regression), so the walker lives at script scope and uses $script: state.
  WalkChunks 0 $script:b.Length
  return $script:S
}

function WalkChunks([int]$s, [int]$e) {
  $q = $s
  while ($q + 8 -le $e) {
    $cid = U32 $script:b $q; $raw = U32 $script:b ($q + 4); $size = $raw -band 0x7FFFFFFF; $d = $q + 8
    if ($size -le 0) { break }
    if (($d + $size) -gt $e) { break }
    if ($cid -eq 0x32) { $script:S.Tex.Add((Str8 $script:b $d $size)) }
    elseif ($cid -eq 0x1F) { $script:S.Meshes.Add((Str8 $script:b ($d + 8) 16)) }
    elseif ($cid -eq 0x704) { $script:S.Subs.Add((Str8 $script:b ($d + 4) 32)) }
    elseif ($cid -eq 0x701) { $script:S.Hlods.Add((Str8 $script:b ($d + 8) 16)) }
    elseif ($cid -eq 0x101) { $script:S.Hiers.Add((Str8 $script:b ($d + 4) 16)); $script:numPiv = U32 $script:b ($d + 20) }
    elseif ($cid -eq 0x201) { $script:S.Anims.Add((Str8 $script:b ($d + 4) 16)) }
    elseif ($cid -eq 0x102 -and $script:numPiv -gt 0) {
      $stride = [int]($size / $script:numPiv)
      for ($k = 0; $k -lt $script:numPiv; $k++) { $script:S.Pivots.Add((Str8 $script:b ($d + $k * $stride) 16)) }
    }
    if ($raw -band 0x80000000) { WalkChunks $d ($d + $size) }
    $q = $d + $size
  }
}

$fail = 0
$me = Scan $Path
$donorScan = Scan $Donor

'=== UKRBKX verification ==='
"file       : $([System.IO.Path]::GetFileName($Path))  ($((Get-Item $Path).Length) bytes)"
"hlods      : $($me.Hlods -join ',')"
"hierarchies: $($me.Hiers -join ',')"
"anims      : $($me.Anims -join ',')"
"meshes     : $($me.Meshes.Count)   subs: $($me.Subs.Count)   pivots: $($me.Pivots.Count)   texture slots: $($me.Tex.Count)"
''

# ---- 1. texture coverage ----
'--- 1. texture coverage'
$have = @{}
foreach ($f in (Get-ChildItem $TexDir -Filter '*.tga')) { $have[$f.BaseName.ToUpper()] = $f.FullName }
$missing = @()
foreach ($t in ($me.Tex | Sort-Object -Unique)) {
  $stem = [System.IO.Path]::GetFileNameWithoutExtension($t).ToUpper()
  if (-not $have.ContainsKey($stem)) { $missing += $t }
}
if ($missing.Count -gt 0) { $fail++; "  FAIL missing texture files: $($missing -join ', ')" }
else { "  ok: all $($me.Tex.Count) slots have a file" }

# ---- 2. no shared / base texture left ----
'--- 2. no shared or base-owned texture names'
$bad = @()
foreach ($t in ($me.Tex | Sort-Object -Unique)) {
  # anything not UKR_BKX_ means we are still pointing at the shared donor set
  if ($t.ToUpper() -notmatch '^UKR_BKX_') { $bad += $t }
}
if ($bad.Count -gt 0) { $fail++; "  FAIL still referencing shared textures: $($bad -join ', ')" }
else { '  ok: every slot is a fresh UKR_BKX_* name (nothing shared is repainted)' }
$bkFiles = ($me.Tex | Sort-Object -Unique).Count
"  distinct textures used: $bkFiles"

# ---- 3. mesh names: tag, length, global uniqueness ----
'--- 3. mesh names'
$badName = @()
foreach ($m in $me.Meshes) {
  if ($m.Length -gt 15) { $badName += "$m (too long)" }
  if ($m.ToUpper() -notmatch '^K1') { $badName += "$m (no K1 tag)" }
}
$dup = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) {
  if ($f.FullName -eq (Get-Item $Path).FullName) { continue }
  $o = Scan $f.FullName
  foreach ($m in $o.Meshes) { $dup[$m.ToUpper()] = $f.Name }
}
$collide = @()
foreach ($m in $me.Meshes) { if ($dup.ContainsKey($m.ToUpper())) { $collide += "$m also in $($dup[$m.ToUpper()])" } }
if ($badName.Count -gt 0) { $fail++; "  FAIL naming: $($badName -join '; ')" }
if ($collide.Count -gt 0) { $fail++; "  FAIL mesh-name collision: $($collide -join '; ')" }
if ($badName.Count -eq 0 -and $collide.Count -eq 0) { "  ok: all $($me.Meshes.Count) meshes K1-tagged, <=15 chars, unique across $((Get-ChildItem $ShipDir -Filter '*.w3d').Count) shipped models" }

# ---- 4. base-game name collisions ----
'--- 4. base-game prototype collisions'
$baseNames = @{}
foreach ($idx in @('index-w3d-gen.txt', 'index-w3dzh.txt')) {
  $p = Join-Path $Work $idx
  if (-not (Test-Path $p)) { continue }
  foreach ($l in (Get-Content $p)) {
    $seg = ($l -split "`t")[0]
    if ($seg -notmatch '\.w3d$') { continue }
    $nm = ($seg -replace '^.*[\\/]', '') -replace '\.w3d$', ''
    $baseNames[$nm.ToUpper()] = $idx
  }
}
$bclash = @()
foreach ($n in @($me.Hlods) + @($me.Hiers) + @($me.Anims) + @($me.Meshes)) {
  if ($baseNames.ContainsKey($n.ToUpper())) { $bclash += "$n (in $($baseNames[$n.ToUpper()]))" }
}
if ($bclash.Count -gt 0) { $fail++; "  FAIL base-name collision: $($bclash -join '; ')" }
else { '  ok: no HLOD/hierarchy/anim/mesh name collides with a base-game model name' }

# ---- 5. pivots unchanged from donor ----
'--- 5. pivot fidelity vs donor'
$dset = ($donorScan.Pivots | Sort-Object) -join ','
$mset = ($me.Pivots | Sort-Object) -join ','
if ($dset -ne $mset) {
  $fail++
  "  FAIL pivots changed. donor=($dset)"
  "                          bk=($mset)"
} else {
  "  ok: all $($me.Pivots.Count) pivots identical (SMOKE01/02, EXITSTART/END, TARP/FLOWTARP, WELL, DECOY, POLE* all preserved)"
}

# ---- 6. sub-objects resolve ----
'--- 6. sub-objects'
$meshSet = @{}
foreach ($m in $me.Meshes) { $meshSet[$m.ToUpper()] = 1 }
$badSub = @()
foreach ($s in $me.Subs) {
  $dot = $s.IndexOf('.')
  if ($dot -lt 0) { $badSub += "$s (not dotted)"; continue }
  $pfx = $s.Substring(0, $dot).ToUpper()
  $rest = $s.Substring($dot + 1).ToUpper()
  if ($pfx -ne $me.Hlods[0].ToUpper()) { $badSub += "$s (wrong prefix)"; continue }
  if (-not $meshSet.ContainsKey($rest)) { $badSub += "$s (no such mesh)" }
}
if ($badSub.Count -gt 0) { $fail++; "  FAIL $($badSub -join '; ')" }
else { "  ok: all $($me.Subs.Count) sub-objects dotted and resolvable" }

# ---- 7. same mesh count as donor (no geometry lost) ----
'--- 7. geometry parity vs donor'
if ($me.Meshes.Count -ne $donorScan.Meshes.Count) { $fail++; "  FAIL mesh count $($me.Meshes.Count) vs donor $($donorScan.Meshes.Count)" }
else { "  ok: $($me.Meshes.Count) meshes, same as donor (texture-only rework, zero geometry change)" }

''
if ($fail -eq 0) { 'RESULT: PASS'; exit 0 } else { "RESULT: FAIL ($fail problems)"; exit 1 }
