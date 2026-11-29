# CCXVerify.ps1 - self-contained gate for the UKRCCX family. Checks, per model:
#   1. HLOD name == file name (the INI asks for the file stem)
#   2. hierarchy name == HLOD name and does NOT collide with a base-owned hierarchy (invisible-model bug)
#   3. every HLOD sub-object is dotted "<MODEL>.<MESH>" and resolves to a 0x1F mesh in the SAME file
#   4. every texture name referenced has a file in Art\Textures
#   5. mesh names are <= 15 chars, unique within the file, and globally unique across the whole UKR dir
#      (the prototype registry is global + first-wins, so a shared name = wrong geometry)
#   6. anim header name matches, so Animation = MODEL.MODEL resolves
# Exit 1 on any failure.
param(
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$Work = 'C:\Users\libby\Default Project\mod\work',
  [string]$Prefix = 'UKRCCX'
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# base archive names (for hierarchy-collision detection)
$baseNames = @{}
foreach ($idx in @('index-w3d-gen.txt', 'index-w3dzh.txt')) {
  $p = Join-Path $Work $idx
  if (-not (Test-Path $p)) { continue }
  foreach ($l in (Get-Content $p)) {
    $path = ($l -split "`t")[0]
    if ($path -notmatch '\.w3d$') { continue }
    $nm = ($path -replace '^.*[\\/]', '') -replace '\.w3d$', ''
    $baseNames[$nm.ToLower()] = 1
  }
}
# exact hierarchy names the base registers (duplicate hierarchy name = Load_Tree rejects ours)
$baseHier = @{}
$hn = Join-Path $Work 'hlodnames.txt'
if (Test-Path $hn) {
  foreach ($l in (Get-Content $hn)) {
    $parts = $l -split '\s*\|\s*'
    if ($parts.Count -ge 1) { $baseHier[$parts[0].Trim().ToLower()] = 1 }
  }
}
foreach ($k in $baseNames.Keys) { $baseHier[$k] = 1 }

$texFiles = @{}
foreach ($f in (Get-ChildItem $TexDir -File)) { $texFiles[$f.Name.ToLower()] = 1 }

$files = Get-ChildItem $ShipDir -Filter "$Prefix*.w3d" | Sort-Object Name
if ($files.Count -eq 0) { "no $Prefix models found"; exit 1 }

$fail = 0
$warn = 0
# global mesh-name registry across the whole ship dir
$meshOwner = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) {
  $bb = [System.IO.File]::ReadAllBytes($f.FullName)
  $pp = 0
  while ($pp + 8 -le $bb.Length) {
    $c = U32 $bb $pp; $r = U32 $bb ($pp + 4); $s = $r -band 0x7FFFFFFF
    $dd = $pp + 8; $ce = $dd + $s
    if ($ce -gt $bb.Length) { break }
    if ($c -eq 0x1F -and $s -ge 108) {
      $mn = (StrA $bb ($dd + 8) 16).ToLower()
      if ($meshOwner.ContainsKey($mn)) { $meshOwner[$mn] = $meshOwner[$mn] + ',' + $f.Name } else { $meshOwner[$mn] = $f.Name }
    }
    $pp = $ce
  }
}

foreach ($f in $files) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $stem = $f.BaseName.ToUpper()
  $hlod = $null; $hier = $null; $anim = $null
  $meshes = New-Object System.Collections.Generic.List[string]
  $subs = New-Object System.Collections.Generic.List[string]
  $texs = New-Object System.Collections.Generic.List[string]
  $script:st = @{ Hlod = $null; Hier = $null; Anim = $null; Meshes = $meshes; Subs = $subs; Texs = $texs }
  function Walk([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF
      $data = $p + 8; $cend = $data + $size
      if ($size -le 0) { break }
      if ($cend -gt $e) { break }
      if ($cid -eq 0x701 -and $size -ge 40) {
        $script:st.Hlod = StrA $b ($data + 8) 16
        $script:st.Hier = StrA $b ($data + 24) 16
      }
      elseif ($cid -eq 0x101 -and $size -ge 24) { $script:st.Hier = StrA $b ($data + 4) 16 }
      elseif ($cid -eq 0x201 -and $size -ge 36) { $script:st.Anim = StrA $b ($data + 4) 16 }
      elseif ($cid -eq 0x281 -and $size -ge 36) { $script:st.Anim = StrA $b ($data + 4) 16 }
      elseif ($cid -eq 0x1F -and $size -ge 108) { $script:st.Meshes.Add((StrA $b ($data + 8) 16)) }
      elseif ($cid -eq 0x704 -and $size -ge 36) { $script:st.Subs.Add((StrA $b ($data + 4) 32)) }
      elseif ($cid -eq 0x32 -and $size -gt 0) { $script:st.Texs.Add((StrA $b $data $size)) }
      if ($raw -band 0x80000000) { Walk $data $cend }
      $p = $cend
    }
  }
  Walk 0 $b.Length
  $hlod = $script:st.Hlod; $hier = $script:st.Hier; $anim = $script:st.Anim

  if (-not $hlod) { "FAIL {0,-16} no HLOD_HEADER" -f $f.Name; $fail++; continue }
  if ($hlod.ToUpper() -ne $stem) { "FAIL {0,-16} HLOD name '$hlod' != file stem '$stem'" -f $f.Name; $fail++ }
  if ($hier.ToUpper() -ne $stem) { "FAIL {0,-16} hierarchy '$hier' != model '$stem'" -f $f.Name; $fail++ }
  if ($baseHier.ContainsKey($hier.ToLower())) { "FAIL {0,-16} hierarchy '$hier' collides with base-owned name (invisible model)" -f $f.Name; $fail++ }
  if (-not $anim) { "WARN {0,-16} no ANIMATION header (Animation= may not resolve)" -f $f.Name; $warn++ }
  elseif ($anim.ToUpper() -ne $stem) { "FAIL {0,-16} anim '$anim' != model '$stem' (Animation= won't resolve)" -f $f.Name; $fail++ }

  $meshSet = @{}
  foreach ($m in $script:st.Meshes) {
    $mu = $m.ToUpper()
    if ($mu.Length -gt 15) { "FAIL {0,-16} mesh name too long: $m" -f $f.Name; $fail++ }
    if ($meshSet.ContainsKey($mu)) { "FAIL {0,-16} duplicate mesh name in file: $m" -f $f.Name; $fail++ }
    $meshSet[$mu] = 1
    $ml = $m.ToLower()
    if ($meshOwner.ContainsKey($ml)) {
      $owners = $meshOwner[$ml] -split ','
      if ($owners.Count -gt 1) { "FAIL {0,-16} mesh prototype '$m' shared with: {1} (first-wins registry)" -f $f.Name, (($owners | Where-Object { $_ -ne $f.Name }) -join ','); $fail++ }
    }
  }
  foreach ($su in $script:st.Subs) {
    $dot = $su.IndexOf('.')
    if ($dot -lt 0) { "FAIL {0,-16} sub-object not dotted: $su" -f $f.Name; $fail++; continue }
    $pfx = $su.Substring(0, $dot).ToUpper()
    $rest = $su.Substring($dot + 1).ToUpper()
    if ($pfx -ne $stem) { "FAIL {0,-16} sub prefix '$pfx' != model '$stem'" -f $f.Name; $fail++; continue }
    if (-not $meshSet.ContainsKey($rest)) { "FAIL {0,-16} sub '$su' has no matching mesh in file" -f $f.Name; $fail++ }
  }
  if ($script:st.Subs.Count -ne $script:st.Meshes.Count) {
    "WARN {0,-16} {1} sub-objects vs {2} meshes" -f $f.Name, $script:st.Subs.Count, $script:st.Meshes.Count; $warn++
  }
  $missing = 0
  foreach ($t in $script:st.Texs) {
    if (-not $texFiles.ContainsKey($t.ToLower())) { "FAIL {0,-16} texture file missing: $t" -f $f.Name; $missing++; $fail++ }
  }
  'ok   {0,-16} hlod/hier/anim=ok  meshes={1,2} subs={2,2} texRefs={3,2} missingTex={4}' -f $f.Name, $script:st.Meshes.Count, $script:st.Subs.Count, $script:st.Texs.Count, $missing
}

''
'=== CCXVerify summary ==='
"models        : $($files.Count)"
"failures      : $fail"
"warnings      : $warn"
if ($fail -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
