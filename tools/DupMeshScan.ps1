# DupMeshScan.ps1 - find files containing DUPLICATE mesh names (0x1F) inside one w3d.
#
# WHY: ConvertModel.ps1 truncates "<TAG><LEAF>" to 15 chars (the mesh-name field limit). Two distinct
# donor meshes can truncate to the SAME 15-char name, which silently merges different geometry under one
# prototype - the first-wins registry then renders the wrong part (barrels, muzzles, turetts).
# A truncation collision is detectable as two 0x1F chunks sharing a name in one file.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D'
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$badFiles = 0; $totalDup = 0
foreach ($f in (Get-ChildItem $Dir -Filter 'ukr*.w3d' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  $names = New-Object System.Collections.Generic.List[string]
  function Walk([int]$s, [int]$e) {
    $p = $s
    while ($p + 8 -le $e) {
      $cid = U32 $b $p
      $raw = U32 $b ($p + 4)
      $size = $raw -band 0x7FFFFFFF
      $data = $p + 8
      if ($size -le 0) { break }
      if (($data + $size) -gt $e) { break }
      if ($cid -eq 0x1F -and $size -ge 108) { $script:names.Add((Str $b ($data + 8) 16)) }
      elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
      $p = $data + $size
    }
  }
  $script:names = $names
  Walk 0 $b.Length

  $dups = @($names | Group-Object | Where-Object { $_.Count -gt 1 })
  if ($dups.Count -gt 0) {
    $badFiles++
    $totalDup += $dups.Count
    '{0,-26} DUPLICATE MESH NAMES: {1}' -f $f.Name, $dups.Count
    $dups | ForEach-Object { '     {0}  x{1}' -f $_.Name, $_.Count }
  }
}
''
"files with duplicate mesh names: $badFiles   (distinct colliding names: $totalDup)"
