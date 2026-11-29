# list texture names referenced by W3D files (0x30/0x31/0x32) and check availability
param([string[]]$Files = @('UKRW1WORKER.w3d','UKRV1TECH.w3d','UKRCMDHQ.w3d','UKRL1TANK.w3d'))
$root = 'mod\uk\Art\W3D'
$texDir = 'mod\uk\Art\Textures'
$allTex = Get-ChildItem $texDir -File | ForEach-Object { $_.Name.ToLower() }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
foreach ($f in $Files) {
  $b = [IO.File]::ReadAllBytes((Join-Path $root $f))
  # walk all chunks depth-first, collect 0x32 strings
  $names = New-Object System.Collections.Generic.List[string]
  $stack = New-Object System.Collections.Generic.Stack[object]
  $stack.Push(@(0, $b.Length))
  while ($stack.Count -gt 0) {
    $it = $stack.Pop(); $s = [int]$it[0]; $e = [int]$it[1]
    $p = $s
    while ($p + 8 -le $e) {
      $cid = ([int]$b[$p]) -bor ([int]$b[$p+1] -shl 8) -bor ([int]$b[$p+2] -shl 16) -bor ([int]$b[$p+3] -shl 24)
      $raw = ([int]$b[$p+4]) -bor ([int]$b[$p+5] -shl 8) -bor ([int]$b[$p+6] -shl 16) -bor ([int]$b[$p+7] -shl 24)
      $sz = $raw -band 0x7FFFFFFF; $sub = [bool]($raw -band 0x80000000)
      $d = $p + 8; $ce = $d + $sz
      if ($ce -gt $e) { break }
      if ($cid -eq 0x32) { $names.Add((StrA $b $d $sz)) }
      if ($sub) { $stack.Push(@($d, $ce)) }
      $p = $ce
    }
  }
  Write-Host ('=== ' + $f)
  foreach ($n in $names) {
    $found = $allTex -contains $n.ToLower()
    Write-Host ('  {0}  -> {1}' -f $n, $(if ($found) { 'FOUND' } else { 'MISSING' }))
  }
}
