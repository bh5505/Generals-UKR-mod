# W3DReprefixSubs.ps1 - rewrite the prefix of every HLOD sub-object (0x704) to the file's own model name.
#
# Needed because W3DPatch drops the "MODEL." prefix from a dotted sub-object when it applies a mesh map,
# and does not restore it when the model identity is renamed. A sub-object whose prefix does not match the
# HLOD name fails to resolve (invisible building) and any Hide/ShowSubObject on it is a hard crash.
#
# The 0x704 chunks live inside HLOD_LOD_ARRAY inside HLOD, so this walks RECURSIVELY.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [string]$NewPrefix = ''    # default: the file's HLOD name
)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$b = [System.IO.File]::ReadAllBytes($Path)
$script:hlod = $null
function FindHlod([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF
    $data = $p + 8; $cend = $data + $size
    if ($size -le 0) { break }
    if ($cend -gt $e) { break }
    if ($cid -eq 0x701 -and $size -ge 40) { $script:hlod = StrA $b ($data + 8) 16 }
    elseif ($raw -band 0x80000000) { FindHlod $data $cend }
    $p = $cend
  }
}
FindHlod 0 $b.Length
if (-not $script:hlod) { throw "no HLOD_HEADER in $Path" }
$prefix = $NewPrefix
if (-not $prefix) { $prefix = $script:hlod }

$script:changed = 0
$script:seen = 0
function Refix([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF
    $data = $p + 8; $cend = $data + $size
    if ($size -le 0) { break }
    if ($cend -gt $e) { break }
    if ($cid -eq 0x704 -and $size -ge 36) {
      $script:seen++
      $cur = StrA $b ($data + 4) 32
      $dot = $cur.IndexOf('.')
      $meshPart = $cur
      if ($dot -ge 0) { $meshPart = $cur.Substring($dot + 1) }
      $want = $prefix + '.' + $meshPart
      if ($want.Length -gt 31) { throw "sub name too long: $want" }
      if ($cur -ne $want) {
        for ($k = 0; $k -lt 32; $k++) { $b[$data + 4 + $k] = 0 }
        $nb = [System.Text.Encoding]::ASCII.GetBytes($want)
        [Array]::Copy($nb, 0, $b, $data + 4, $nb.Length)
        $script:changed++
      }
    }
    elseif ($raw -band 0x80000000) { Refix $data $cend }
    $p = $cend
  }
}
Refix 0 $b.Length
if ($script:changed -gt 0) { [System.IO.File]::WriteAllBytes($Path, $b) }
"{0}: HLOD={1}  subs seen={2}  rewritten={3}" -f (Split-Path $Path -Leaf), $prefix, $script:seen, $script:changed
