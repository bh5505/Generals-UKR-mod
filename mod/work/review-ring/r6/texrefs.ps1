# texrefs.ps1 - list every 0x32 TEXTURE_NAME string in a W3D. ASCII only.
param([Parameter(Mandatory=$true)][string]$Path)
$b = [IO.File]::ReadAllBytes($Path)
Write-Host ("=== " + [IO.Path]::GetFileName($Path))
$seen = New-Object 'System.Collections.Generic.HashSet[string]'
$i = 0
while ($i -lt $b.Length - 8) {
  $id = ([int]$b[$i]) -bor ([int]$b[$i+1] -shl 8) -bor ([int]$b[$i+2] -shl 16) -bor ([int]$b[$i+3] -shl 24)
  $raw = ([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
  $hasKids = (($raw -band 0x80000000) -ne 0)
  $sz = $raw -band 0x7FFFFFFF
  $base = $id -band 0x7FFFFFFF
  if ($base -eq 0x32) {
    $o = $i + 8
    $nm = ''
    while ($o -lt $b.Length -and $b[$o] -ne 0 -and $nm.Length -lt 128) { $nm += [char]$b[$o]; $o++ }
    if ($nm -and $seen.Add($nm)) { Write-Host ("  TEX " + $nm) }
  }
  if ($hasKids) { $i += 8 } else { $i += 8 + $sz }
  if ($sz -lt 0) { break }
}
