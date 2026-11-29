# W3DTexList.ps1 - recursively list all TEXTURE_NAME (0x32) chunk strings in a w3d file
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$found = New-Object System.Collections.Generic.List[string]
function Walk([int]$start, [int]$end) {
  $p = $start
  while ($p + 8 -le $end) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $end) { break }
    if ($cid -eq 0x32 -and $size -ge 4) {
      $cap = $size
      if ($cap -gt 64) { $cap = 64 }
      $found.Add((StrAt $b $data $cap))
    }
    elseif ($raw -band 0x80000000) {
      Walk $data ($data + $size)
    }
    $p = $data + $size
  }
}
Walk 0 $b.Length
$uniq = $found | Sort-Object -Unique
'file: ' + (Split-Path $Path -Leaf) + '  refs=' + $found.Count + '  unique=' + $uniq.Count
$uniq | ForEach-Object { '  ' + $_ }
