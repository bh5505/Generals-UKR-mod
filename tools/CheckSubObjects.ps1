# CheckSubObjects.ps1 - TWO hard rules that each cause an invisible building or a crash:
#
#  1. every HLOD sub-object (0x704) must be named "<MODEL>.<MESH>" where MESH is a mesh in the
#     same file. A bare name never resolves (meshes register as "<container>.<mesh>"), so the
#     engine tries to load it as a FILE, the sub-object is NULL and the model renders nothing.
#
#  2. every HideSubObject/ShowSubObject token in the INI must resolve to one of those names.
#     An unresolved token hits DEBUG_CRASH("ASSET ERROR: SubObject %s not found")
#     (W3DModelDraw::doHideShowSubObjs, W3DModelDraw.cpp:2363) = hard crash.
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'IniSource.ps1')
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$badSubs = 0; $badHide = 0
$subsByModel = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $hlod = $null
  $meshes = New-Object System.Collections.Generic.List[string]
  $boxes = New-Object System.Collections.Generic.List[string]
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
      if ($cid -eq 0x701 -and $size -ge 40) { $script:hlod = (Str $b ($data + 8) 16) }
      elseif ($cid -eq 0x1F -and $size -ge 108) { $script:meshes.Add((Str $b ($data + 8) 16)) }
      elseif ($cid -eq 0x740 -and $size -ge 40) { $script:boxes.Add((Str $b ($data + 8) 32)) }
      elseif ($cid -eq 0x704 -and $size -ge 36) { $script:subs.Add((Str $b ($data + 4) 32)) }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:hlod = $null; $script:meshes = $meshes; $script:boxes = $boxes; $script:subs = $subs
  Walk 0 $b.Length
  if (-not $hlod) { continue }   # a file with no HLOD (doodad/prop) has no sub-objects to validate
  $subsByModel[$hlod.ToUpper()] = $subs

  # a sub-object may legitimately name a MESH (0x1F) or a COLLISION BOX prototype (0x740).
  # All 9 base _A4 construction donors do the latter - it is engine-legal, not a defect.
  $leafSet = @{}
  foreach ($m in $meshes) {
    $mu = $m.ToUpper()
    $leaf = if ($mu.Contains('.')) { $mu.Substring($mu.LastIndexOf('.') + 1) } else { $mu }
    $leafSet[$leaf] = 1
  }
  foreach ($bx in $boxes) {
    $bu = $bx.ToUpper()
    $leaf = if ($bu.Contains('.')) { $bu.Substring($bu.LastIndexOf('.') + 1) } else { $bu }
    $leafSet[$leaf] = 1
    # the box prototype name itself is a global key - it must not carry a foreign prefix
    if ($bu.Contains('.') -and $bu.Substring(0, $bu.IndexOf('.')) -ne $hlod.ToUpper()) {
      $badSubs++; 'RULE1b {0,-20} box prototype has foreign prefix: {1}' -f $f.Name, $bx
    }
  }
  foreach ($su in $subs) {
    $dot = $su.IndexOf('.')
    if ($dot -lt 0) {
      $badSubs++; 'RULE1 {0,-20} sub-object not dotted: {1}' -f $f.Name, $su
      continue
    }
    $pfx = $su.Substring(0, $dot).ToUpper()
    $rest = $su.Substring($dot + 1).ToUpper()
    if ($pfx -ne $hlod.ToUpper()) { $badSubs++; 'RULE1 {0,-20} wrong prefix: {1} (model {2})' -f $f.Name, $su, $hlod }
    elseif (-not $leafSet.ContainsKey($rest)) { $badSubs++; 'RULE1 {0,-20} no such mesh/box: {1}' -f $f.Name, $su }
  }
}

$lines = Read-FactionIni $Ini
$curModel = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*Model\s*=\s*(\S+)\s*$') {
    $m = $matches[1].ToUpper()
    $curModel = if ($subsByModel.ContainsKey($m)) { $m } else { $null }
    continue
  }
  if ($lines[$i] -match '^\s*(HideSubObject|ShowSubObject)\s*=\s*(.+?)\s*$' -and $curModel) {
    $set = @{}
    foreach ($s in $subsByModel[$curModel]) { $set[$s.ToUpper()] = 1 }
    foreach ($tok in ($matches[2] -split '\s+')) {
      if (-not $tok -or $tok -eq 'None') { continue }
      if (-not $set.ContainsKey($tok.ToUpper())) {
        $badHide++; 'RULE2 line {0,-6} model {1}: unresolved sub-object "{2}" (HARD CRASH)' -f ($i+1), $curModel, $tok
      }
    }
  }
}
''
'=== CheckSubObjects summary ==='
"models scanned        : $($subsByModel.Count)"
"bad sub-object names  : $badSubs   (rule 1 - invisible model)"
"unresolved hide/show  : $badHide   (rule 2 - hard crash)"
if ($badSubs -eq 0 -and $badHide -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
