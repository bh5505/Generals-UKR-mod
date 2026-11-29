# W3DPivotDump.ps1 - dump HIERARCHY_HEADER + every PIVOTS record (name, parent, translation,
# euler, quaternion) plus the HLOD header for reference. Read-only diagnostic.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }
$p = 0
while ($p + 8 -le $b.Length) {
  $cid = U32 $b $p
  $raw = U32 $b ($p + 4)
  $size = $raw -band 0x7FFFFFFF
  $data = $p + 8
  $cend = $data + $size
  if ($size -le 0 -or $cend -gt $b.Length) { break }
  if ($cid -eq 0x100) {
    $q = $data
    while ($q + 8 -le $cend) {
      $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
      if ($c2 -eq 0x101 -and $s2 -ge 36) {
        # W3dHierarchyStruct: Version(4) Name[16] NumPivots(4) Center(12) = 36
        'HIERARCHY_HEADER Version=0x{0:X8} NumPivots={1} Name=[{2}] Center=({3:0.###},{4:0.###},{5:0.###})' -f `
          (U32 $b $d2), (U32 $b ($d2+20)), (Str $b ($d2+4) 16), (F32 $b ($d2+24)), (F32 $b ($d2+28)), (F32 $b ($d2+32))
      }
      elseif ($c2 -eq 0x102) {
        $n = [int]($s2 / 60)
        "PIVOTS n=$n  (payload $s2)"
        for ($i = 0; $i -lt $n; $i++) {
          $o = $d2 + $i * 60
          $nm = Str $b $o 16
          $par = U32 $b ($o + 16)
          $tx = F32 $b ($o + 20); $ty = F32 $b ($o + 24); $tz = F32 $b ($o + 28)
          $ex = F32 $b ($o + 32); $ey = F32 $b ($o + 36); $ez = F32 $b ($o + 40)
          $qw = F32 $b ($o + 44); $qx = F32 $b ($o + 48); $qy = F32 $b ($o + 52); $qz = F32 $b ($o + 56)
          '  [{0,2}] {1,-16} parent={2,3} T=({4:0.###},{5:0.###},{6:0.###}) E=({7:0.###},{8:0.###},{9:0.###}) Q=({10:0.####},{11:0.####},{12:0.####},{13:0.####})' -f `
            $i, $nm, $par, '', $tx, $ty, $tz, $ex, $ey, $ez, $qw, $qx, $qy, $qz
        }
      }
      elseif ($c2 -eq 0x103) { 'PIVOT_FIXUPS payload={0}' -f $s2 }
      $q = $d2 + $s2
    }
  }
  elseif ($cid -eq 0x700) {
    $q = $data
    while ($q + 8 -le $cend) {
      $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
      if ($c2 -eq 0x701 -and $s2 -ge 40) {
        'HLOD_HEADER Version=0x{0:X8} LODs={1} Name=[{2}] Hier=[{3}]' -f (U32 $b $d2), (U32 $b ($d2+4)), (Str $b ($d2+8) 16), (Str $b ($d2+24) 16)
      }
      $q = $d2 + $s2
    }
  }
  $p = $cend
}
