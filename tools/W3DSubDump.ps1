# W3DSubDump.ps1 - walk a w3d and list all 0x704 sub-object names + 0x1F mesh names
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrAt([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$subCount = 0
function Walk([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = U32 $b $pos
    $raw = U32 $b ($pos + 4)
    $size = $raw -band 0x7FFFFFFF
    $data = $pos + 8
    $cend = $data + $size
    if ($cend -gt $end) { break }
    if ($cid -eq 0x704 -and $size -ge 36) {
      $bone = U32 $b $data
      $nm = StrAt $b ($data + 4) 32
      $script:subCount++
      "SUB  bone={0,-4} name=[{1}]" -f $bone, $nm
    }
    elseif ($cid -eq 0x1F -and $size -ge 108) {
      $nm = StrAt $b ($data + 8) 16
      $cn = StrAt $b ($data + 24) 16
      "MESH name=[{0}] container=[{1}]" -f $nm, $cn
    }
    if ($raw -band 0x80000000) { Walk $data $cend }
    $pos = $cend
  }
}
Walk 0 $b.Length
