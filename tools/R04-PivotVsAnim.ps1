# R04-PivotVsAnim.ps1 - compare the BIND pivot translations/rotations against the ANIMATION
# frame-0 values. Tells us definitively whether anim channels are absolute or deltas.
param([string]$Model = 'UKRI1REBEL.w3d', [string]$AnimName = '')
$ErrorActionPreference = 'Stop'
$mp = Join-Path 'mod\uk\Art\W3D' $Model
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
$md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp, '')
if ($md.PivotParent -eq $null) { Write-Host 'no pivots'; exit 1 }
$n = $md.PivotParent.Length
Write-Host ('pivots: ' + $n)
Write-Host ''
Write-Host 'idx  parent   bindT(x,y,z)                    bindQ(x,y,z,w)                  animT(x,y,z)                    animQ(x,y,z,w)'
for ($i = 0; $i -lt $n; $i++) {
  Write-Host ('{0,-4} {1,-6} ({2,8:N3},{3,8:N3},{4,8:N3})  ({5,7:N3},{6,7:N3},{7,7:N3},{8,7:N3})' -f `
    $i, $md.PivotParent[$i], $md.PivotPX[$i], $md.PivotPY[$i], $md.PivotPZ[$i], `
    $md.PivotQX[$i], $md.PivotQY[$i], $md.PivotQZ[$i], $md.PivotQW[$i])
}
Write-Host ''
Write-Host ('animations: ' + (@($md.AnimNames) -join ', '))

# re-read the raw channels of one anim and print frame0 values per pivot so we can compare directly
function U32([byte[]]$d, [int]$o) { return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24) }
function U16([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
$b = [IO.File]::ReadAllBytes($mp)
$pos = 0
$want = $AnimName
if (-not $want) { $want = @($md.AnimNames)[0] }
Write-Host ('raw frame-0 channels of ' + $want + ':')
while (($pos + 8) -le $b.Length) {
  $cid = U32 $b $pos
  $raw = U32 $b ($pos + 4)
  $size = $raw -band 0x7FFFFFFFL
  $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0x200) {
    # find header name
    $p = $data; $nm = ''
    while (($p + 8) -le $cend) {
      $c2 = U32 $b $p; $s2 = (U32 $b ($p + 4)) -band 0x7FFFFFFFL
      if ($c2 -eq 0x201) { $s=''; for ($k=0;$k -lt 16;$k++){ $ch=$b[$p+8+4+$k]; if($ch -eq 0){break}; $s += [char]$ch }; $nm = $s; break }
      $p = $p + 8 + $s2
    }
    if ($nm -eq $want) {
      $p = $data
      while (($p + 8) -le $cend) {
        $c2 = U32 $b $p; $s2 = (U32 $b ($p + 4)) -band 0x7FFFFFFFL
        $d2 = $p + 8; $e2 = $d2 + $s2
        if ($e2 -gt $cend) { break }
        if ($c2 -eq 0x202) {
          $ff = U16 $b $d2; $lf = U16 $b ($d2+2); $vl = U16 $b ($d2+4); $fl = U16 $b ($d2+6); $pv = U16 $b ($d2+8)
          $fr = $lf - $ff + 1
          if (12 + $fr * $vl * 4 -eq $s2) {
            $v = @()
            for ($k = 0; $k -lt $vl; $k++) { $v += ('{0,8:N4}' -f (F32 $b ($d2 + 12 + $k*4))) }
            Write-Host ('  pivot={0,-3} kind={1,-2} vlen={2} : {3}' -f $pv, $fl, $vl, ($v -join ' '))
          }
        }
        $p = $e2
      }
      break
    }
  }
  $pos = $cend
}
