# W3DMeshCompare.ps1 - compare mesh GEOMETRY across w3d files.
# For each 0x1F MESH chunk: hash the chunk bytes with all 0x32 TEXTURE_NAME sub-chunk
# data zeroed out (so texture renames don't count as differences). Reports, per mesh
# name present in >1 file, whether the masked geometry hash is consistent.
param([Parameter(Mandatory=$true)][string[]]$Paths)
$ErrorActionPreference = 'Stop'
$pl = New-Object System.Collections.Generic.List[string]
foreach ($x in $Paths) { foreach ($t in ($x -split ',')) { $t = $t.Trim(); if ($t.Length -gt 0) { $pl.Add($t) } } }
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
function MaskTexNames([byte[]]$d, [int]$start, [int]$end) {
  $p = $start
  while ($p + 8 -le $end) {
    $cid = U32 $d $p
    $raw = U32 $d ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $end) { break }
    if ($cid -eq 0x32) { for ($k = $data; $k -lt ($data + $size); $k++) { $d[$k] = 0 } }
    elseif ($raw -band 0x80000000) { MaskTexNames $d $data ($data + $size) }
    $p = $data + $size
  }
}
function MeshHashes([byte[]]$b) {
  $h = @{}
  function WalkM([int]$start, [int]$end) {
    $p = $start
    while ($p + 8 -le $end) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $end) { break }
      if ($cid -eq 0x1F -and $size -ge 108) {
        $nm = StrAt $b ($data + 8) 16
        $chunk = New-Object byte[] $size
        [Array]::Copy($b, $data, $chunk, 0, $size)
        for ($k = 8; $k -lt 40; $k++) { $chunk[$k] = 0 }
        MaskTexNames $chunk 108 $size
        $sha = [System.Security.Cryptography.SHA1]::Create()
        $hash = [BitConverter]::ToString($sha.ComputeHash($chunk))
        $h[$nm] = $hash
      }
      elseif ($raw -band 0x80000000) { WalkM $data ($data + $size) }
      $p = $data + $size
    }
  }
  WalkM 0 $b.Length
  return $h
}
$all = @{}
foreach ($f in $pl) {
  $b = [System.IO.File]::ReadAllBytes($f)
  $hm = MeshHashes $b
  $label = Split-Path $f -Leaf
  $all[$label] = $hm
  $line = 'file ' + $label + ' meshes: ' + $hm.Keys.Count
  Write-Output $line
}
# collect names and recount properly
$names = @{}
foreach ($k in $all.Keys) { foreach ($m in $all[$k].Keys) { $names[$m] = 1 } }
$keyList = @($names.Keys)
foreach ($m in $keyList) {
  $cnt = 0
  foreach ($k in $all.Keys) { if ($all[$k].ContainsKey($m)) { $cnt++ } }
  $names[$m] = $cnt
}
Write-Output '=== mesh names shared by >1 file: geometry consistency ==='
foreach ($m in ($names.Keys | Sort-Object)) {
  $cnt = $names[$m]
  if ($cnt -le 1) { continue }
  $hashes = @{}
  foreach ($k in $all.Keys) { if ($all[$k].ContainsKey($m)) { $hv = $all[$k][$m].Substring(0, 12); $hashes[$hv] = 1 } }
  if ($hashes.Count -eq 1) { Write-Output ('  {0,-18} in {1} files: GEOMETRY IDENTICAL' -f $m, $cnt) }
  else { Write-Output ('  {0,-18} in {1} files: ** GEOMETRY DIFFERS ({2} variants) **' -f $m, $cnt, $hashes.Count) }
}
