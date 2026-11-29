# dumpuv.ps1 - dump the raw 0x48/0x4A UV chunk of the FIRST mesh in a W3D, so the real
# record layout can be read instead of guessed.
param([Parameter(Mandatory=$true)][string]$Path, [int]$MaxMeshes = 1)
$b = [IO.File]::ReadAllBytes($Path)
$meshCount = 0
$i = 0
while ($i -lt ($b.Length - 8) -and $meshCount -lt $MaxMeshes) {
  $id = ([int]$b[$i]) -bor ([int]$b[$i+1] -shl 8) -bor ([int]$b[$i+2] -shl 16) -bor ([int]$b[$i+3] -shl 24)
  $raw = ([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
  $hasKids = (($raw -band 0x80000000) -ne 0)
  $sz = $raw -band 0x7FFFFFFF
  $base = $id -band 0x7FFFFFFF
  if ($hasKids) {
    if ($base -eq 0x1F) {
      $meshCount++
      $nm = ''; $o = $i + 8
      for ($k = 0; $k -lt 16; $k++) { $c = $b[$o+8+$k]; if ($c -eq 0) { break }; $nm += [char]$c }
      Write-Host ("=== MESH '" + $nm + "' at " + $i + "  payload=" + $sz)
      # walk this mesh's children
      $d = $i + 8; $e = $i + 8 + $sz; $j = $d
      while ($j -lt ($e - 8)) {
        $cid = ([int]$b[$j]) -bor ([int]$b[$j+1] -shl 8) -bor ([int]$b[$j+2] -shl 16) -bor ([int]$b[$j+3] -shl 24)
        $craw = ([int]$b[$j+4]) -bor ([int]$b[$j+5] -shl 8) -bor ([int]$b[$j+6] -shl 16) -bor ([int]$b[$j+7] -shl 24)
        $ck = (($craw -band 0x80000000) -ne 0); $cs = $craw -band 0x7FFFFFFF
        $cb = $cid -band 0x7FFFFFFF
        Write-Host ("  child 0x{0:X4} size={1} kids={2}" -f $cb, $cs, $ck)
        if ($cb -eq 0x38) {
          # MATERIAL_PASS: walk its 0x48 children
          $d2 = $j + 8; $e2 = $j + 8 + $cs; $k2 = $d2
          while ($k2 -lt ($e2 - 8)) {
            $gid = ([int]$b[$k2]) -bor ([int]$b[$k2+1] -shl 8) -bor ([int]$b[$k2+2] -shl 16) -bor ([int]$b[$k2+3] -shl 24)
            $graw = ([int]$b[$k2+4]) -bor ([int]$b[$k2+5] -shl 8) -bor ([int]$b[$k2+6] -shl 16) -bor ([int]$b[$k2+7] -shl 24)
            $gk = (($graw -band 0x80000000) -ne 0); $gs = $graw -band 0x7FFFFFFF
            $gb = $gid -band 0x7FFFFFFF
            Write-Host ("    pass-child 0x{0:X4} size={1} kids={2}" -f $gb, $gs, $gk)
            if ($gb -eq 0x48) {
              $d3 = $k2 + 8; $e3 = $k2 + 8 + $gs; $k3 = $d3
              while ($k3 -lt ($e3 - 8)) {
                $hid = ([int]$b[$k3]) -bor ([int]$b[$k3+1] -shl 8) -bor ([int]$b[$k3+2] -shl 16) -bor ([int]$b[$k3+3] -shl 24)
                $hraw = ([int]$b[$k3+4]) -bor ([int]$b[$k3+5] -shl 8) -bor ([int]$b[$k3+6] -shl 16) -bor ([int]$b[$k3+7] -shl 24)
                $hs = $hraw -band 0x7FFFFFFF
                $hb = $hid -band 0x7FFFFFFF
                Write-Host ("      stage-child 0x{0:X4} size={1}" -f $hb, $hs)
                if ($hb -eq 0x4A) {
                  Write-Host ("        UV CHUNK size=" + $hs + "  recordSize=" + [Math]::Round($hs / [Math]::Max(1, ($hs/8))) + " n8=" + [int]($hs/8))
                  $cnt = [int]($hs / 8)
                  $show = [Math]::Min($cnt, 6)
                  for ($q = 0; $q -lt $show; $q++) {
                    $off = $k3 + 8 + $q * 8
                    $u = [BitConverter]::ToSingle($b, $off)
                    $v = [BitConverter]::ToSingle($b, $off + 4)
                    Write-Host ("          [{0}] u={1:N4} v={2:N4}   (raw {3:X2} {4:X2} {5:X2} {6:X2} | {7:X2} {8:X2} {9:X2} {10:X2})" -f $q, $u, $v, $b[$off],$b[$off+1],$b[$off+2],$b[$off+3],$b[$off+4],$b[$off+5],$b[$off+6],$b[$off+7])
                  }
                  # stats
                  $mn = 1e9; $mx = -1e9; $mnv = 1e9; $mxv = -1e9
                  for ($q = 0; $q -lt $cnt; $q++) {
                    $off = $k3 + 8 + $q * 8
                    $u = [BitConverter]::ToSingle($b, $off); $v = [BitConverter]::ToSingle($b, $off + 4)
                    if ($u -lt $mn) { $mn = $u }; if ($u -gt $mx) { $mx = $u }
                    if ($v -lt $mnv) { $mnv = $v }; if ($v -gt $mxv) { $mxv = $v }
                  }
                  Write-Host ("          UV range u [{0:N3} .. {1:N3}]  v [{2:N3} .. {3:N3}]  n={4}" -f $mn,$mx,$mnv,$mxv,$cnt)
                }
                if ($hs -lt 0) { break }
                $k3 += 8 + $hs
              }
            }
            if ($gs -lt 0) { break }
            $k2 += 8 + $gs
          }
        }
        if ($cs -lt 0) { break }
        $j += 8 + $cs
      }
    }
    $i += 8
  } else {
    $i += 8 + $sz
  }
}
