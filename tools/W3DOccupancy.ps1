# W3DOccupancy.ps1 - ASCII map of mesh coverage in the XY plane (all meshes, all Z), NxN grid.
# Used to find genuinely empty ground beside a building for a standalone add-on model.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$Grid = 40,
  [double]$Half = 80,
  [double]$MinZ = 0,
  [double]$MaxZ = 100
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
$cell = (2 * $Half) / $Grid
$count = New-Object 'int[,]' $Grid, $Grid
$zmax = New-Object 'double[,]' $Grid, $Grid

function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x00 -and ($raw -band 0x80000000)) {
      $q = $data
      while ($q + 8 -le ($data + $size)) {
        $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
        if ($s2 -le 0 -or ($d2 + $s2) -gt ($data + $size)) { break }
        if ($c2 -eq 0x02) {
          $n = [int]($s2 / 12)
          for ($i = 0; $i -lt $n; $i++) {
            $x = F32 $b ($d2 + $i*12); $y = F32 $b ($d2 + $i*12 + 4); $z = F32 $b ($d2 + $i*12 + 8)
            if ($z -lt $script:MinZ -or $z -gt $script:MaxZ) { continue }
            $gx = [int](($x + $script:Half) / $script:cell); $gy = [int](($y + $script:Half) / $script:cell)
            if ($gx -lt 0 -or $gx -ge $script:Grid -or $gy -lt 0 -or $gy -ge $script:Grid) { continue }
            $script:count[$gx, $gy]++
            if ($z -gt $script:zmax[$gx, $gy]) { $script:zmax[$gx, $gy] = $z }
          }
        }
        $q = $d2 + $s2
      }
    }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
$script:MinZ = $MinZ; $script:MaxZ = $MaxZ
Walk 0 $b.Length

'FILE ' + (Split-Path $Path -Leaf) + "  Z filter $MinZ..$MaxZ  grid $Grid over +/-$Half  (cell=$([math]::Round($cell,2)))"
'X across (left=-Half), Y down (top=-Half).  digit = max Z / 10 (0..9), . = empty'
$header = '      '
for ($gx = 0; $gx -lt $Grid; $gx += 4) { $header += ('{0,-4}' -f [int](-$Half + $gx*$cell)) }
$header
for ($gy = 0; $gy -lt $Grid; $gy++) {
  $line = '{0,5} ' -f [int](-$Half + $gy*$cell)
  for ($gx = 0; $gx -lt $Grid; $gx++) {
    if ($count[$gx,$gy] -eq 0) { $line += '.' }
    else {
      $d = [int]($zmax[$gx,$gy] / 10.0)
      if ($d -gt 9) { $d = 9 }
      $line += [string]$d
    }
  }
  $line
}
'' 
'--- candidate empty ground (radius 6 cells all clear) ---'
for ($gy = 6; $gy -lt $Grid-6; $gy += 3) {
  for ($gx = 6; $gx -lt $Grid-6; $gx += 3) {
    $ok = $true
    for ($dy = -4; $dy -le 4 -and $ok; $dy++) {
      for ($dx = -4; $dx -le 4 -and $ok; $dx++) {
        if ($count[$gx+$dx, $gy+$dy] -ne 0) { $ok = $false }
      }
    }
    if ($ok) {
      $wx = -$Half + $gx*$cell; $wy = -$Half + $gy*$cell
      'free at X={0,6:0.0} Y={1,6:0.0}  (r={2:0.0} from origin)' -f $wx, $wy, [Math]::Sqrt($wx*$wx+$wy*$wy)
    }
  }
}
