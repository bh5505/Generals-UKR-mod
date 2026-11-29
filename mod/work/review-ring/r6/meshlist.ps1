# meshlist.ps1 - fast W3D mesh/sub-object lister. ASCII only.
# W3D chunk = [u32 LE id][u32 LE size], where the HIGH BIT OF SIZE marks "has children".
param([Parameter(Mandatory=$true)][string]$Path)
if (-not (Test-Path $Path)) { Write-Host ("MISSING " + $Path); return }
$b = [IO.File]::ReadAllBytes($Path)
Write-Host ("=== " + [IO.Path]::GetFileName($Path) + "  (" + $b.Length + " B)")
# iterative walk with an explicit stack of (start,end) end offsets
$stack = New-Object System.Collections.ArrayList
$i = 0
$end = $b.Length
while ($i -lt ($end - 8)) {
  $id = ([int]$b[$i]) -bor ([int]$b[$i+1] -shl 8) -bor ([int]$b[$i+2] -shl 16) -bor ([int]$b[$i+3] -shl 24)
  $rawsize = ([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
  $hasChildren = (($rawsize -band 0x80000000) -ne 0)
  $sz = $rawsize -band 0x7FFFFFFF
  $base = $id -band 0x7FFFFFFF
  if ($sz -lt 0 -or ($i + 8 + $sz) -gt $b.Length) { Write-Host ("  ABORT at " + $i + " id=" + $base + " sz=" + $sz); break }
  if ($base -eq 0x1F) {
    $o = $i + 8
    $nm = ''; for ($k = 0; $k -lt 16; $k++) { $c = $b[$o+8+$k]; if ($c -eq 0) { break }; $nm += [char]$c }
    $cn = ''; for ($k = 0; $k -lt 16; $k++) { $c = $b[$o+24+$k]; if ($c -eq 0) { break }; $cn += [char]$c }
    $tris = ([int]$b[$o+40]) -bor ([int]$b[$o+41] -shl 8) -bor ([int]$b[$o+42] -shl 16) -bor ([int]$b[$o+43] -shl 24)
    $vrts = ([int]$b[$o+44]) -bor ([int]$b[$o+45] -shl 8) -bor ([int]$b[$o+46] -shl 16) -bor ([int]$b[$o+47] -shl 24)
    Write-Host ("  MESH {0,-18} container={1,-12} tris={2} verts={3}" -f $nm, $cn, $tris, $vrts)
  }
  if ($base -eq 0x704) {
    $o = $i + 8
    $bone = ([int]$b[$o]) -bor ([int]$b[$o+1] -shl 8) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+3] -shl 24)
    $nm = ''; for ($k = 0; $k -lt 32; $k++) { $c = $b[$o+4+$k]; if ($c -eq 0) { break }; $nm += [char]$c }
    Write-Host ("    SUB bone={0} '{1}'" -f $bone, $nm)
  }
  if ($base -eq 0x101) {
    # HLOD header: version u32, then Name[32], HierarchyName[32]
    $o = $i + 8 + 4
    $nm = ''; for ($k = 0; $k -lt 32; $k++) { $c = $b[$o+$k]; if ($c -eq 0) { break }; $nm += [char]$c }
    $hn = ''; for ($k = 0; $k -lt 32; $k++) { $c = $b[$o+32+$k]; if ($c -eq 0) { break }; $hn += [char]$c }
    Write-Host ("  HLOD name='{0}' hierarchy='{1}'" -f $nm, $hn)
  }
  if ($hasChildren) { $i += 8 } else { $i += 8 + $sz }
}
