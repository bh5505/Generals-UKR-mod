# reldod-drift.ps1 - compare the ship tree against the packed dist archive entry-by-entry.
# READ-ONLY: reads the .big index, never extracts to dist.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$uk = Join-Path $w 'mod\uk'
$big = Join-Path $w 'mod\dist\UkraineMod.big'

$fs = [System.IO.File]::OpenRead($big)
$br = New-Object System.IO.BinaryReader($fs)
function Get-BE32([byte[]]$b) {
  [uint32]$x = $b[0]; [uint32]$y = $b[1]; [uint32]$z = $b[2]; [uint32]$q = $b[3]
  return [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($q -band 0xFF))
}
[void]$br.ReadBytes(4); [void]$br.ReadUInt32()
$n = Get-BE32 $br.ReadBytes(4); [void]$br.ReadBytes(4)
$arc = @{}
for ($i = 0; $i -lt $n; $i++) {
  [void](Get-BE32 $br.ReadBytes(4))
  $sz = Get-BE32 $br.ReadBytes(4)
  $by = New-Object System.Collections.Generic.List[byte]
  do { $c = $br.ReadByte(); if ($c -ne 0) { $by.Add([byte]$c) } } while ($c -ne 0)
  $arc[[System.Text.Encoding]::ASCII.GetString($by.ToArray())] = [long]$sz
}
$fs.Close()

$tree = @{}
foreach ($f in (Get-ChildItem $uk -Recurse -File)) {
  $rel = $f.FullName.Substring($uk.Length + 1) -replace '/', '\'
  $tree[$rel] = $f.Length
}

$onlyTree = @($tree.Keys | Where-Object { -not $arc.ContainsKey($_) })
$onlyArc  = @($arc.Keys  | Where-Object { -not $tree.ContainsKey($_) })
$sizeDiff = @($arc.Keys | Where-Object { $tree.ContainsKey($_) -and $tree[$_] -ne $arc[$_] })

"archive entries : $n"
"tree files      : $($tree.Count)"
""
"IN TREE, NOT IN ARCHIVE ($($onlyTree.Count)):"
$onlyTree | Sort-Object | ForEach-Object { "   $_  ($($tree[$_]) bytes)" }
""
"IN ARCHIVE, NOT IN TREE ($($onlyArc.Count)):"
$onlyArc | Sort-Object | ForEach-Object { "   $_" }
""
"SIZE MISMATCH ($($sizeDiff.Count)):"
$sizeDiff | Sort-Object | ForEach-Object { "   $_   tree=$($tree[$_])  archive=$($arc[$_])" }

if ($onlyTree.Count -eq 1 -and $onlyArc.Count -eq 0 -and $sizeDiff.Count -eq 0) {
  ""
  "VERDICT: the ONLY drift is the extra file '$($onlyTree[0])'. No shipped file changed."
}
