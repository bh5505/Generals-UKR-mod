# W3DIdList.ps1 - list ALL identity names in a w3d: every HIERARCHY, HANIM (name+hier),
# and HLOD (name+hier). Files may contain several HLODs.
param([Parameter(Mandatory=$true)][string]$Path)
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
function Walk([int]$start, [int]$end) {
  $p = $start
  while ($p + 8 -le $end) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $end) { break }
    if ($cid -eq 0x101 -and $size -ge 24) { 'HIER     ' + (Str $b ($data + 4) 16) }
    elseif ($cid -eq 0x201 -and $size -ge 36) { 'ANIM     ' + (Str $b ($data + 4) 16) + '   hier=' + (Str $b ($data + 20) 16) }
    elseif ($cid -eq 0x281 -and $size -ge 36) { 'ANIM(c)  ' + (Str $b ($data + 4) 16) + '   hier=' + (Str $b ($data + 20) 16) }
    elseif ($cid -eq 0x701 -and $size -ge 40) { 'HLOD     ' + (Str $b ($data + 8) 16) + '   hier=' + (Str $b ($data + 24) 16) }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
Walk 0 $b.Length
