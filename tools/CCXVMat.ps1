# CCXVMat.ps1 - dump vertex material info (0x2D W3dVertexMaterialStruct) + shader (0x29) per mesh,
# so we know what the HOUSECOLOR player-colour multiply actually does to our textures.
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [float][BitConverter]::ToSingle($d, $o) }
function StrA([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$pos = 0
while ($pos + 8 -le $b.Length) {
  $cid = U32 $b $pos; $raw = U32 $b ($pos + 4); $size = $raw -band 0x7FFFFFFF
  $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0 -and ($raw -band 0x80000000)) {
    $name = ''
    $vms = New-Object System.Collections.Generic.List[string]
    $shaders = New-Object System.Collections.Generic.List[string]
    $p = $data
    while ($p + 8 -le $cend) {
      $cid2 = U32 $b $p; $raw2 = U32 $b ($p + 4); $size2 = $raw2 -band 0x7FFFFFFF
      $d2 = $p + 8; $e2 = $d2 + $size2
      if ($e2 -gt $cend) { break }
      if ($cid2 -eq 0x1F -and $size2 -ge 108) { $name = StrA $b ($d2 + 8) 16 }
      elseif ($cid2 -eq 0x29) {
        $n = [int]($size2 / 16)
        for ($i = 0; $i -lt $n; $i++) {
          $o = $d2 + $i * 16
          $shaders.Add(('src={0} dst={1} fog={2} pri={3}' -f $b[$o], $b[$o + 1], $b[$o + 2], $b[$o + 3]))
        }
      }
      elseif ($cid2 -eq 0x2A) {
        $q = $d2
        while ($q + 8 -le $e2) {
          $c3 = U32 $b $q; $r3 = U32 $b ($q + 4); $s3 = $r3 -band 0x7FFFFFFF; $d3 = $q + 8
          if (($d3 + $s3) -gt $e2) { break }
          if ($c3 -eq 0x2B) {
            $r = $d3
            while ($r + 8 -le ($d3 + $s3)) {
              $c4 = U32 $b $r; $r4 = U32 $b ($r + 4); $s4 = $r4 -band 0x7FFFFFFF; $d4 = $r + 8
              if (($d4 + $s4) -gt ($d3 + $s3)) { break }
              if ($c4 -eq 0x2D -and $s4 -ge 40) {
                $flags = U32 $b $d4
                $ar = F32 $b ($d4 + 4); $ag = F32 $b ($d4 + 8); $ab = F32 $b ($d4 + 12)
                $dr = F32 $b ($d4 + 16); $dg = F32 $b ($d4 + 20); $db = F32 $b ($d4 + 24)
                $sr = F32 $b ($d4 + 28); $sg = F32 $b ($d4 + 32); $sb = F32 $b ($d4 + 36)
                $vms.Add(('flags=0x{0:X} amb=({1:N2},{2:N2},{3:N2}) diff=({4:N2},{5:N2},{6:N2}) spec=({7:N2},{8:N2},{9:N2})' -f $flags, $ar, $ag, $ab, $dr, $dg, $db, $sr, $sg, $sb))
              }
              $r = $d4 + $s4
            }
          }
          $q = $d3 + $s3
        }
      }
      $p = $e2
    }
    '{0,-18} shaders[{1}]: {2}' -f $name, $shaders.Count, ($shaders -join ' | ')
    for ($i = 0; $i -lt $vms.Count; $i++) { '   vmat{0}: {1}' -f $i, $vms[$i] }
  }
  $pos = $cend
}
