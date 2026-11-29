# r6-geomaudit.ps1 - roster-wide geometry audit using the renderer's mesh knowledge.
# For every model the identity table names, report: mesh count, tri count, texture count,
# and a NAME-MASKED geometry hash. Two identities sharing a hash are the same object on the
# battlefield, whatever their cameos say.
#
# This is the function the renderer uniquely provides: the image model never sees the mesh.
param(
  [string]$Identities = 'mod\work\ui\B07-identities.tsv',
  [string]$W3D = 'mod\uk\Art\W3D',
  [string]$OutCsv = 'mod\work\review-ring\r6\geometry-audit.csv'
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

# name-masking hash: every 2..32 char printable run terminated by NUL becomes one marker byte.
# Binary float geometry survives untouched, so equal hashes == equal geometry.
function Get-GeomKey([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $out = New-Object System.Collections.Generic.List[byte]
  $i = 0
  while ($i -lt $b.Length) {
    $c = $b[$i]
    if ($c -ge 32 -and $c -lt 127) {
      $j = $i
      while ($j -lt $b.Length -and $b[$j] -ge 32 -and $b[$j] -lt 127) { $j++ }
      $runLen = $j - $i
      $nul = ($j -lt $b.Length -and $b[$j] -eq 0)
      if ($runLen -ge 2 -and $nul) { $out.Add(0x01); $i = $j + 1; continue }
      for ($k = $i; $k -lt $j; $k++) { $out.Add($b[$k]) }
      $i = $j
      continue
    }
    $out.Add($c)
    $i++
  }
  $arr = $out.ToArray()
  $sha = [System.Security.Cryptography.SHA256]::Create()
  return (($sha.ComputeHash($arr) | ForEach-Object { $_.ToString('x2') }) -join '')
}

function Get-MeshInfo([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $meshes = 0; $tris = 0; $verts = 0
  $i = 0
  while ($i -lt ($b.Length - 8)) {
    $id = ([int]$b[$i]) -bor ([int]$b[$i+1] -shl 8) -bor ([int]$b[$i+2] -shl 16) -bor ([int]$b[$i+3] -shl 24)
    $raw = ([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
    $hasKids = (($raw -band 0x80000000) -ne 0)
    $sz = $raw -band 0x7FFFFFFF
    $base = $id -band 0x7FFFFFFF
    if ($sz -lt 0 -or ($i + 8 + $sz) -gt $b.Length) { break }
    if ($base -eq 0x1F) {
      $o = $i + 8
      $meshes++
      $t = ([int]$b[$o+40]) -bor ([int]$b[$o+41] -shl 8) -bor ([int]$b[$o+42] -shl 16) -bor ([int]$b[$o+43] -shl 24)
      $v = ([int]$b[$o+44]) -bor ([int]$b[$o+45] -shl 8) -bor ([int]$b[$o+46] -shl 16) -bor ([int]$b[$o+47] -shl 24)
      $tris += $t; $verts += $v
    }
    if ($hasKids) { $i += 8 } else { $i += 8 + $sz }
  }
  $o2 = New-Object PSObject
  $o2 | Add-Member -NotePropertyMembers @{ Meshes = $meshes; Tris = $tris; Verts = $verts }
  return $o2
}

$rows = @()
foreach ($line in [IO.File]::ReadLines($Identities)) {
  if ($line -match '^id\s' -or $line -match '^\s*$') { continue }
  $p = $line -split "`t"
  $id = $p[0]; $model = $p[2]; $cat = $p[6]
  if (-not $model) { continue }
  $path = Join-Path $W3D $model
  if (-not (Test-Path $path)) {
    $rows += [pscustomobject]@{ Id = $id; Model = $model; Cat = $cat; Meshes = 0; Tris = 0; GeomKey = 'MISSING'; Bytes = 0 }
    continue
  }
  $mi = Get-MeshInfo $path
  $key = Get-GeomKey $path
  $rows += [pscustomobject]@{
    Id = $id; Model = $model; Cat = $cat
    Meshes = $mi.Meshes; Tris = $mi.Tris
    GeomKey = $key.Substring(0, 16)
    Bytes = (Get-Item $path).Length
  }
}

Write-Host ("=== GEOMETRY AUDIT: {0} identities" -f $rows.Count)
$rows | Sort-Object -Property GeomKey, Id | Format-Table -AutoSize | Out-String -Width 110 | Write-Host

Write-Host "=== DUPLICATE GEOMETRY GROUPS (same mesh bytes, different identities) ==="
Write-Host "    An identity pair here renders as the SAME OBJECT in game, whatever their cameos show."
$groups = $rows | Where-Object { $_.GeomKey -ne 'MISSING' } | Group-Object -Property GeomKey | Where-Object { $_.Count -gt 1 }
if ($groups.Count -eq 0) {
  Write-Host "    none"
} else {
  foreach ($g in $groups) {
    $ids = ($g.Group | ForEach-Object { $_.Id }) -join ' == '
    Write-Host ("    {0}`n      key {1}  tris {2}  {3}" -f $ids, $g.Name, $g.Group[0].Tris, $g.Group[0].Model)
  }
}
Write-Host ("    {0} duplicate groups covering {1} identities" -f $groups.Count, (($groups | ForEach-Object { $_.Count }) | Measure-Object -Sum).Sum)
$rows | Export-Csv -Path $OutCsv -NoTypeInformation
Write-Host ("csv -> " + $OutCsv)
