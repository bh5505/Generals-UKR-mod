# FixPrototypes.ps1 - rename collision-box prototypes (0x740) and repair every HLOD sub-object
# prefix in a converted .w3d.
#
# WHY THIS EXISTS (found 2026-11-27 by the Black Market agent):
#   0x740 BOX chunks carry a globally-registered prototype name ("UBBLACKMKT_A4.BOX06"), exactly like
#   a mesh name. ConvertModel renamed 0x1F meshes but not these, so:
#     * the conversion kept a BASE GLA prototype name in our file (first-wins bleed point), and
#     * the engine would on-demand load the base donor .w3d to satisfy it, and
#     * CheckSubObjects rule 1 flagged the sub-object because its prefix was the OLD model name.
#   All 9 base _A4 construction donors use this pattern, so it affects the whole campaign.
#
# This tool:
#   1. renames every 0x740 prototype Name to "<MODEL>.<TAG><postdot>"
#   2. rewrites EVERY 0x704 sub-object to "<MODEL>.<TAG><postdot>" so the prefix always matches
#      the model and the leaf always matches the renamed mesh/box name
#   3. is idempotent: running twice changes nothing
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [Parameter(Mandatory=$true)][string]$Model,
  [Parameter(Mandatory=$true)][string]$Tag,
  [switch]$Quiet
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
function WriteStr([byte[]]$d, [int]$o, [int]$cap, [string]$s) {
  if ($s.Length -gt ($cap - 1)) { throw "name too long for $cap-byte field: $s" }
  for ($k = 0; $k -lt $cap; $k++) { $d[$o + $k] = 0 }
  $bytes = [System.Text.Encoding]::ASCII.GetBytes($s)
  [Array]::Copy($bytes, 0, $d, $o, $bytes.Length)
}

$mu = $Model.ToUpper()
$tu = $Tag.ToUpper()

# ---- pass 1: collect mesh names (0x1F) and box names (0x740) so we know the valid leaves ----
$meshes = @{}      # upper leaf -> true
$boxes = New-Object System.Collections.Generic.List[object]
function Scan([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $e) { break }
    if ($cid -eq 0x1F -and $size -ge 108) {
      $nm = (Str $b ($data + 8) 16).ToUpper()
      $leaf = if ($nm.Contains('.')) { $nm.Substring($nm.LastIndexOf('.') + 1) } else { $nm }
      $meshes[$leaf] = $true
    }
    elseif ($cid -eq 0x740 -and $size -ge 40) {
      $boxes.Add([pscustomobject]@{ Off = $data + 8; Cur = (Str $b ($data + 8) 32) })
    }
    elseif ($raw -band 0x80000000) { Scan $data ($data + $size) }
    $p = $data + $size
  }
}
Scan 0 $b.Length

# ---- pass 2: rename box prototypes ----
$boxRenames = 0
foreach ($bx in $boxes) {
  $cur = $bx.Cur
  $leaf = if ($cur.Contains('.')) { $cur.Substring($cur.LastIndexOf('.') + 1) } else { $cur }
  $new = $mu + '.' + $tu + $leaf.ToUpper()
  if ($new -ne $cur) {
    WriteStr $b $bx.Off 32 $new
    $boxRenames++
  }
  $meshes[($tu + $leaf.ToUpper())] = $true
}

# ---- pass 3: normalise every sub-object to <MODEL>.<TAG><leaf> ----
$subFixes = 0
$problems = New-Object System.Collections.Generic.List[string]
function FixSubs([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $e) { break }
    if ($cid -eq 0x704 -and $size -ge 36) {
      $cur = Str $b ($data + 4) 32
      $leaf = if ($cur.Contains('.')) { $cur.Substring($cur.LastIndexOf('.') + 1) } else { $cur }
      $newLeaf = $tu + $leaf.ToUpper()
      $new = $mu + '.' + $newLeaf
      if ($new -ne $cur) {
        if ($new.Length -le 31) {
          WriteStr $b ($data + 4) 32 $new
          $script:subFixes++
        } else { $script:problems.Add('sub too long: ' + $new) }
      }
      if (-not $meshes.ContainsKey($newLeaf)) { $script:problems.Add('leaf has no mesh/box: ' + $newLeaf) }
    }
    elseif ($raw -band 0x80000000) { FixSubs $data ($data + $size) }
    $p = $data + $size
  }
}
FixSubs 0 $b.Length

[System.IO.File]::WriteAllBytes($Path, $b)
if (-not $Quiet) {
  '{0,-26} boxes renamed={1,3} subs fixed={2,3} {3}' -f (Split-Path $Path -Leaf), $boxRenames, $subFixes, $(if ($problems.Count) { 'PROBLEMS: ' + $problems.Count } else { 'ok' })
  if ($problems.Count) { $problems | Sort-Object -Unique | Select-Object -First 5 | ForEach-Object { '     ! ' + $_ } }
}
