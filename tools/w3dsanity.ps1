# w3dsanity.ps1 - structural integrity vs the engine's expectations.
# Reports: top-level chunk sum vs file length, and any node whose children don't
# exactly fill (declared size - payload). A bad parent size = payload/children
# misparsed by the engine => geometry silently never loads.
param([Parameter(Mandatory=$true)][string]$Path)
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
$script:bad = New-Object System.Collections.Generic.List[string]
$script:topSum = 0
function Walk([int]$start, [int]$end, [int]$depth, [string]$pathLabel) {
  $p = $start
  while ($p + 8 -le $end) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $hasKids = [bool]($raw -band 0x80000000)
    $data = $p + 8
    if ($size -le 0) { $script:bad.Add(($pathLabel + ' zero/neg size at ' + $p)); break }
    if (($data + $size) -gt $end) { $script:bad.Add(($pathLabel + ' overflow id=0x{0:X} size={1} at {2}' -f $cid, $size, $p)); break }
    if ($hasKids) {
      # walk children, measure how many bytes they actually occupy
      $cp = $data; $childBytes = 0; $kids = 0
      while (($cp + 8) -le ($data + $size)) {
        $craw = U32 $b ($cp + 4)
        $csz = $craw -band 0x7FFFFFFF
        if ($csz -le 0) { break }
        $cp += 8 + $csz; $childBytes += 8 + $csz; $kids++
        if ($cp -gt ($data + $size)) { break }
      }
      if ($childBytes -ne $size) {
        $script:bad.Add(('{0} NODE FILL MISMATCH id=0x{1:X} declared={2} children={3} delta={4} kids={5} off={6}' -f $pathLabel, $cid, $size, $childBytes, ($size - $childBytes), $kids, $p))
      }
      Walk $data ($data + $size) ($depth + 1) ($pathLabel + '>0x' + ('{0:X}' -f $cid))
    }
    if ($depth -eq 0) { $script:topSum += 8 + $size }
    $p = $data + $size
  }
}
Walk 0 $b.Length 0 ''
$name = Split-Path $Path -Leaf
'{0,-24} {1,10} bytes  topsum={2,10}  {3}' -f $name, $b.Length, $script:topSum, $(if ($script:topSum -eq $b.Length) { 'topsum OK' } else { '*** TOPSUM MISMATCH ***' })
if ($script:bad.Count -gt 0) {
  '   STRUCTURE PROBLEMS: ' + $script:bad.Count
  $script:bad | Select-Object -First 6 | ForEach-Object { '     ' + $_ }
} else { '   structure: clean' }
