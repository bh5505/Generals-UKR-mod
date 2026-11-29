# FixHideSubObjects.ps1 - HideSubObject/ShowSubObject names must match the model's actual
# sub-object names, which are "<MODEL>.<MESH>". A name that doesn't resolve hits
# DEBUG_CRASH("ASSET ERROR: SubObject %s not found") in W3DModelDraw::doHideShowSubObjs
# (W3DModelDraw.cpp:2363) and hard-crashes the game.
# This script rewrites each HideSubObject/ShowSubObject token to "<MODEL>.<TOKEN>" for every
# ConditionState whose Model= is one of our UKR models, and verifies the result against the
# real sub-object list read from the .w3d.
param(
  [Parameter(Mandatory=$true)][string]$Ini,
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

# sub-object names per shipped model (upper-case set)
$subsByModel = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $list = New-Object System.Collections.Generic.List[string]
  function Walk([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x704 -and $size -ge 36) { $script:list.Add((Str $b ($data + 4) 32)) }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:list = $list
  Walk 0 $b.Length
  $subsByModel[$f.BaseName.ToUpper()] = $list
}

$lines = [System.IO.File]::ReadAllLines($Ini)
$curModel = $null
$changed = 0; $verified = 0; $unknown = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*Model\s*=\s*(\S+)\s*$') {
    $m = $matches[1].ToUpper()
    $curModel = if ($subsByModel.ContainsKey($m)) { $m } else { $null }
    continue
  }
  if ($lines[$i] -match '^\s*ConditionState\s*=') { continue }
  if ($lines[$i] -match '^(\s*)(HideSubObject|ShowSubObject)(\s*=\s*)(.+?)\s*$') {
    if (-not $curModel) { continue }
    $indent = $matches[1]; $kw = $matches[2]; $eq = $matches[3]; $val = $matches[4]
    $set = @{}
    foreach ($s in $subsByModel[$curModel]) { $set[$s.ToUpper()] = $s }
    $out = New-Object System.Collections.Generic.List[string]
    foreach ($tok in ($val -split '\s+')) {
      if (-not $tok) { continue }
      if ($tok -eq 'NONE' -or $tok -eq 'None') { $out.Add('None'); continue }
      $tc = $tok.ToUpper()
      if ($set.ContainsKey($tc)) {
        # already dotted and valid
        $out.Add($tok); $verified++
      } elseif ($set.ContainsKey($curModel + '.' + $tc)) {
        $out.Add($curModel + '.' + $tc); $verified++
      } else {
        $out.Add($tok)
        $unknown.Add($curModel + ' -> ' + $tok)
      }
    }
    $new = $indent + $kw + $eq + ($out -join ' ')
    if ($new -ne $lines[$i]) { $lines[$i] = $new; $changed++ }
  }
}
[System.IO.File]::WriteAllLines($Ini, $lines)
"lines rewritten : $changed"
"tokens verified : $verified"
if ($unknown.Count -gt 0) {
  "UNRESOLVED (would crash) : $($unknown.Count)"
  $unknown | Sort-Object -Unique | ForEach-Object { '   ! ' + $_ }
} else { 'all sub-object references resolve against the shipped models' }
