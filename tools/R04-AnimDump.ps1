# R04-AnimDump.ps1 - dump ANIMATION(0x200)/ANIM_HEADER(0x201)/ANIM_CHANNEL(0x202)/ANIM_BIT_CHANNEL(0x203)
# raw bytes so the real layout is established from data, not guessed.
param([Parameter(Mandatory=$true)][string]$Model, [int]$MaxAnims = 3)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) {
  return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24)
}
function U16([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) }
function Hex([byte[]]$d, [int]$o, [int]$n) {
  $s = ''
  for ($i = 0; $i -lt $n; $i++) { if ($o + $i -lt $d.Length) { $s += ('{0:X2} ' -f $d[$o+$i]) } }
  return $s.Trim()
}
function Str([byte[]]$d, [int]$o, [int]$n) {
  $s = ''
  for ($i = 0; $i -lt $n; $i++) { if ($o + $i -ge $d.Length) { break }
    $c = [int]$d[$o+$i]; if ($c -eq 0) { break }
    if ($c -ge 32 -and $c -lt 127) { $s += [char]$c } else { $s += ('\x{0:X2}' -f $c) } }
  return $s
}

$b = [IO.File]::ReadAllBytes($Model)
$script:B = $b
$script:Seen = 0
Write-Host ('FILE ' + (Split-Path $Model -Leaf))

# collect each 0x200 ANIMATION node with its children, walking the tree
$script:Anims = New-Object System.Collections.Generic.List[object]
function Walk([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = U32 $script:B $pos
    $raw = U32 $script:B ($pos + 4)
    $hasKids = [bool](($raw -band 0x80000000L) -ne 0)
    $size = $raw -band 0x7FFFFFFFL
    $data = $pos + 8; $cend = $data + $size
    if ($cend -gt $end) { break }
    if ($cid -eq 0x200) {
      $script:Anims.Add(@{ start = $data; end = $cend })
    }
    if ($hasKids) { Walk $data $cend }
    $pos = $cend
  }
}
Walk 0 $b.Length
Write-Host ('animation nodes: ' + $script:Anims.Count)

# for each anim, list its direct children
$ai = 0
foreach ($a in $script:Anims) {
  if ($ai -ge $MaxAnims) { break }
  Write-Host ''
  Write-Host ('--- ANIM #' + $ai + '  payload ' + ($a.end - $a.start) + ' bytes ---')
  $p = $a.start
  $ch = 0
  while (($p + 8) -le $a.end) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $hasKids = [bool](($raw -band 0x80000000L) -ne 0)
    $size = $raw -band 0x7FFFFFFFL
    $data = $p + 8; $cend = $data + $size
    if ($cend -gt $a.end) { break }
    if ($cid -eq 0x201) {
      Write-Host ('  ANIM_HEADER size=' + $size)
      Write-Host ('    bytes : ' + (Hex $b $data 48))
      Write-Host ('    u32[0..3]: ' + (U32 $b $data) + ' ' + (U32 $b ($data+4)) + ' ' + (U32 $b ($data+8)) + ' ' + (U32 $b ($data+12)))
      Write-Host ('    str@4  : "' + (Str $b ($data+4) 16) + '"')
      Write-Host ('    str@20 : "' + (Str $b ($data+20) 16) + '"')
      if ($size -ge 44) {
        Write-Host ('    as W3DFileHeader: ver=' + (U32 $b $data) + ' name="' + (Str $b ($data+4) 16) + '" hier="' + (Str $b ($data+20) 16) + '" frames=' + (U32 $b ($data+36)) + ' rate=' + (U32 $b ($data+40)))
      }
    }
    elseif ($cid -eq 0x202) {
      $ch++
      if ($ch -le 4) {
        Write-Host ('  ANIM_CHANNEL size=' + $size + '  ' + (Hex $b $data 16))
        Write-Host ('    u16: first=' + (U16 $b $data) + ' last=' + (U16 $b ($data+2)) + ' vlen=' + (U16 $b ($data+4)) + ' flags=0x' + ('{0:X4}' -f (U16 $b ($data+6))) + ' pivot=' + (U16 $b ($data+8)) + ' pad=' + (U16 $b ($data+10)))
      }
    }
    elseif ($cid -eq 0x203) {
      $ch++
      if ($ch -le 4) {
        Write-Host ('  ANIM_BIT_CHANNEL size=' + $size + '  ' + (Hex $b $data 16))
        Write-Host ('    u16: first=' + (U16 $b $data) + ' last=' + (U16 $b ($data+2)) + ' flags=0x' + ('{0:X4}' -f (U16 $b ($data+4))) + ' pivot=' + (U16 $b ($data+6)))
      }
    }
    $p = $cend
  }
  Write-Host ('  channels in this anim: ' + $ch)
  $ai++
}
