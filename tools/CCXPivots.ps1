# CCXPivots.ps1 - dump pivots of a w3d with parent + translation + rotation, joined to the HLOD
# sub-objects so we can see where each mesh actually lands in world space.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function I32([byte[]]$d, [int]$o) { $v = U32 $d $o; if ($v -ge 2147483648) { return [int]($v - 4294967296) } return [int]$v }
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$script:nPiv = 0
$script:pivData = 0; $script:pivSize = 0
$script:subs = New-Object System.Collections.Generic.List[object]
function Scan([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF
    $data = $p + 8
    if ($size -le 0) { break }
    if (($data + $size) -gt $e) { break }
    if ($cid -eq 0x101 -and $size -ge 24) { $script:nPiv = U32 $b ($data + 20) }
    elseif ($cid -eq 0x102) { $script:pivData = $data; $script:pivSize = $size }
    elseif ($cid -eq 0x704 -and $size -ge 36) { $script:subs.Add([pscustomobject]@{ Bone = (U32 $b $data); Name = (StrA $b ($data + 4) 32) }) }
    elseif ($raw -band 0x80000000) { Scan $data ($data + $size) }
    $p = $data + $size
  }
}
Scan 0 $b.Length
if ($script:nPiv -eq 0 -or $script:pivSize -eq 0) { 'no pivots'; return }
$stride = [int]($script:pivSize / $script:nPiv)
"pivots=$($script:nPiv) stride=$stride"
$pivs = @()
for ($k = 0; $k -lt $script:nPiv; $k++) {
  $o = $script:pivData + $k * $stride
  $pivs += [pscustomobject]@{
    Index = $k
    Name  = (StrA $b $o 16)
    Par   = (I32 $b ($o + 16))
    Tx    = (F32 $b ($o + 20)); Ty = (F32 $b ($o + 24)); Tz = (F32 $b ($o + 28))
    Ex    = (F32 $b ($o + 32)); Ey = (F32 $b ($o + 36)); Ez = (F32 $b ($o + 40))
    Qx    = (F32 $b ($o + 44)); Qy = (F32 $b ($o + 48)); Qz = (F32 $b ($o + 52)); Qw = (F32 $b ($o + 56))
  }
}
# world position = accumulated translations along the parent chain (ignore rotation for a rough figure,
# but report whether the chain has any non-identity rotation)
foreach ($pv in $pivs) {
  $wx = 0.0; $wy = 0.0; $wz = 0.0
  $c = $pv
  $guard = 0
  $rot = $false
  while ($c -ne $null -and $guard -lt 64) {
    $wx += $c.Tx; $wy += $c.Ty; $wz += $c.Tz
    if ([Math]::Abs($c.Qx) + [Math]::Abs($c.Qy) + [Math]::Abs($c.Qz) -gt 0.001) { $rot = $true }
    if ($c.Par -lt 0 -or $c.Par -ge $pivs.Count) { break }
    if ($c.Par -eq $c.Index) { break }
    $c = $pivs[$c.Par]
    $guard++
  }
  $sub = @($script:subs | Where-Object { $_.Bone -eq $pv.Index } | ForEach-Object { $_.Name })
  $subTxt = if ($sub.Count -gt 0) { ($sub -join ',') } else { '' }
  '{0,3} {1,-16} par={2,3}  local({3,8:N2},{4,8:N2},{5,8:N2})  world~({6,8:N2},{7,8:N2},{8,8:N2}) rot={9,-5} {10}' -f `
    $pv.Index, $pv.Name, $pv.Par, $pv.Tx, $pv.Ty, $pv.Tz, $wx, $wy, $wz, $rot, $subTxt
}
