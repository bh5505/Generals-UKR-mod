# R04-ChanFloat.ps1 - print the FLOT values of the first frames of each channel, so the flag
# semantics (0=X 1=Y 2=Z 3,4,5=rot 6=Q) can be confirmed against plausible magnitudes.
param([Parameter(Mandatory=$true)][string]$Model, [int]$MaxAnims = 1, [int]$MaxChan = 12)
$ErrorActionPreference = 'Stop'
function U32([byte[]]$d, [int]$o) { return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24) }
function U16([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
$b = [IO.File]::ReadAllBytes($Model)
$script:B = $b; $script:Anims = New-Object System.Collections.Generic.List[object]
function Walk([int]$pos, [int]$end) {
  while (($pos + 8) -le $end) {
    $cid = U32 $script:B $pos; $raw = U32 $script:B ($pos + 4)
    $hasKids = [bool](($raw -band 0x80000000L) -ne 0); $size = $raw -band 0x7FFFFFFFL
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
  # anim name
  $p = $a.s; $nm = '?'
  while (($p + 8) -le $a.e) {
    $cid = U32 $b $p; $size = (U32 $b ($p + 4)) -band 0x7FFFFFFFL
    if ($cid -eq 0x201) { $s=''; for ($i=0;$i -lt 16;$i++){ $c=$b[$p+8+4+$i]; if($c -eq 0){break}; $s += [char]$c }; $nm = $s; break }
    $p = $p + 8 + $size
  }
  Write-Host ('=== ANIM ' + $ai + ' : ' + $nm + ' ===')
  $p = $a.s; $n = 0
  while (($p + 8) -le $a.e) {
    $cid = U32 $b $p; $size = (U32 $b ($p + 4)) -band 0x7FFFFFFFL
    $data = $p + 8; $cend = $data + $size
    if ($cend -gt $a.e) { break }
    if ($cid -eq 0x202 -and $n -lt $MaxChan) {
      $ff = U16 $b $data; $lf = U16 $b ($data+2); $vl = U16 $b ($data+4); $fl = U16 $b ($data+6); $pv = U16 $b ($data+8); $pad = U16 $b ($data+10)
      $fr = $lf - $ff + 1
      $vals = @()
      for ($k = 0; $k -lt $vl; $k++) { $vals += ('{0:N5}' -f (F32 $b ($data + 12 + $k * 4))) }
      Write-Host ('  ch{0,-3} pivot={1,-3} flags={2,-3} vlen={3} frames={4,-4} v0..={5}' -f $n, $pv, $fl, $vl, $fr, ($vals -join ' '))
      $n++
    }
    $p = $cend
  }
  $ai++
}
