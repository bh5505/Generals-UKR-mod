# R04-ChanDump.ps1 - print (first,last,vlen,flags,pivot) for EVERY channel of the first N anims,
# and test the candidate 12-byte header layout by arithmetic: 12 + frames*vlen*4 == chunksize.
param([Parameter(Mandatory=$true)][string]$Model, [int]$MaxAnims = 1)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24) }
function U16([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) }
$b = [IO.File]::ReadAllBytes($Model)
$script:B = $b; $script:Anims = New-Object System.Collections.Generic.List[object]
function Walk([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = U32 $script:B $pos
    $raw = U32 $script:B ($pos + 4)
    $hasKids = [bool](($raw -band 0x80000000L) -ne 0)
    $size = $raw -band 0x7FFFFFFFL
    $data = $pos + 8; $cend = $data + $size
    if ($cend -gt $end) { break }
    if ($cid -eq 0x200) { $script:Anims.Add(@{ s = $data; e = $cend }) }
    if ($hasKids) { Walk $data $cend }
    $pos = $cend
  }
}
Walk 0 $b.Length
$ai = 0
foreach ($a in $script:Anims) {
  if ($ai -ge $MaxAnims) { break }
  Write-Host ('--- ANIM ' + $ai + ' ---')
  $p = $a.s
  $n = 0
  while (($p + 8) -le $a.e) {
    $cid = U32 $b $p
    $raw = U32 $b ($p + 4)
    $size = $raw -band 0x7FFFFFFFL
    $data = $p + 8; $cend = $data + $size
    if ($cend -gt $a.e) { break }
    if ($cid -eq 0x202) {
      $ff = U16 $b $data; $lf = U16 $b ($data+2); $vl = U16 $b ($data+4); $fl = U16 $b ($data+6); $pv = U16 $b ($data+8); $pad = U16 $b ($data+10)
      $frames = $lf - $ff + 1
      $expect = 12 + $frames * $vl * 4
      $ok = 'OK'
      if ($expect -ne $size) { $ok = ('BAD expect=' + $expect) }
      Write-Host ('  CH n={0,-3} first={1,-4} last={2,-4} vlen={3} flags=0x{4:X4} pivot={5,-3} pad={6,-5} size={7,-6} {8}' -f $n, $ff, $lf, $vl, $fl, $pv, $pad, $size, $ok)
      $n++
    }
    elseif ($cid -eq 0x203) {
      Write-Host ('  BIT size={0} bytes={1}' -f $size, ([string]::Join(' ', @(0..([Math]::Min(15,$size-1)) | ForEach-Object { '{0:X2}' -f $b[$data+$_] }))))
    }
    $p = $cend
  }
  $ai++
}
