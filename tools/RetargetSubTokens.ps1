# RetargetSubTokens.ps1 - rewrite HideSubObject/ShowSubObject tokens to the tagged, dotted form.
#
# WHY: retargeting Model= to a converted model leaves Hide/ShowSubObject tokens naming the ORIGINAL
# sub-object. Converted models tag every mesh (<TAG><MESH>) and dot every sub-object (<MODEL>.<TAG><MESH>),
# so a bare token no longer resolves - and an unresolved token is a HARD CRASH
# (W3DModelDraw::doHideShowSubObjs, W3DModelDraw.cpp:2363).
#
# Method: for each object, read the REAL sub-object list of the model currently assigned to each
# ConditionState, then map each token's leaf onto the model's actual sub-object whose leaf matches.
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# sub-object leaf lists per shipped model
$subsByModel = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $hlod = $null
  $subs = New-Object System.Collections.Generic.List[string]
  function Walk([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x701 -and $size -ge 40) { if (-not $script:h) { $script:h = (Str $b ($data + 8) 16) } }
      elseif ($cid -eq 0x704 -and $size -ge 36) { $script:subs.Add((Str $b ($data + 4) 32)) }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:h = $null; $script:subs = $subs
  Walk 0 $b.Length
  if ($hlod -or $script:h) { $subsByModel[(($script:h))] = $subs }
}

$lines = [System.IO.File]::ReadAllLines($Ini)
$curModel = $null
$fixed = 0; $unresolvable = New-Object System.Collections.Generic.List[string]

for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*Model\s*=\s*(\S+)\s*$') { $curModel = $matches[1].ToUpper(); continue }
  if ($lines[$i] -notmatch '^(\s*)(HideSubObject|ShowSubObject)(\s*=\s*)(.+?)(\s*)$') { continue }
  if (-not $curModel -or -not $subsByModel.ContainsKey($curModel)) { continue }
  $indent = $matches[1]; $kw = $matches[2]; $eq = $matches[3]; $val = $matches[4]; $post = $matches[5]
  if ($val.Trim() -eq 'None') { continue }

  $actual = $subsByModel[$curModel]
  # leaf -> full dotted name
  $leafMap = @{}
  foreach ($a in $actual) {
    $leaf = if ($a.Contains('.')) { $a.Substring($a.LastIndexOf('.') + 1) } else { $a }
    $leafMap[$leaf.ToUpper()] = $a
  }

  $out = New-Object System.Collections.Generic.List[string]
  $dropped = 0
  foreach ($tok in ($val -split '\s+')) {
    if (-not $tok) { continue }
    if ($tok -like ';*') { continue }   # trailing comment - not a token
    $t = $tok.ToUpper()
    # already exact?
    if ($actual -contains $tok) { $out.Add($tok); continue }
    # leaf of the token (strip any prefix)
    $tleaf = if ($t.Contains('.')) { $t.Substring($t.LastIndexOf('.') + 1) } else { $t }
    if ($leafMap.ContainsKey($tleaf)) { $out.Add($leafMap[$tleaf]); continue }
    # donor token without tag: try matching suffix (e.g. TURRET -> M1TURRET)
    $hit = $null
    foreach ($k in $leafMap.Keys) { if ($k.EndsWith($tleaf)) { $hit = $leafMap[$k]; break } }
    if ($hit) { $out.Add($hit); continue }
    # Unmappable: the converter's 15-char aliasing renamed the mesh, so the semantic name no longer
    # exists in the model. These tokens hide cosmetic FX bones (muzzle-flash attach points). Dropping
    # the token leaves the node visible but inert; keeping it is a GUARANTEED hard crash.
    $unresolvable.Add(('L{0} {1} : {2}' -f ($i+1), $curModel, $tok))
    $dropped++
  }
  if ($dropped -gt 0 -and $out.Count -eq 0) {
    # nothing left to hide/show: comment the directive out rather than emit an empty value
    $lines[$i] = $indent + '; ' + $kw + $eq + $val + $post
    $fixed++
    continue
  }
  $newLine = $indent + $kw + $eq + ($out -join ' ') + $post
  if ($newLine -ne $lines[$i]) { $lines[$i] = $newLine; $fixed++ }
}

"sub-object token lines rewritten : $fixed"
"unresolvable tokens              : $($unresolvable.Count)"
$unresolvable | Sort-Object -Unique | Select-Object -First 25 | ForEach-Object { '   ! ' + $_ }

if ($Apply) {
  Copy-Item $Ini ($Ini + '.bak-subtok-' + (Get-Date).ToString('yyyyMMdd-HHmmss')) -Force
  [System.IO.File]::WriteAllLines($Ini, $lines)
  "APPLIED to $Ini"
} elseif (-not $Apply) {
  'DRY RUN - re-run with -Apply to write'
}
