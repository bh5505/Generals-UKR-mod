# W3DTriMap.ps1 - rasterise every triangle of every mesh into a grid of max-height, so you can
# see the real silhouette and any open courtyard.  Also reports a per-mesh summary.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$Grid = 48,
  [double]$Half = 80,
  [double]$MinZ = 0
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$cell = (2 * $Half) / $Grid
$zmax = New-Object 'double[,]' $Grid, $Grid
$cnt  = New-Object 'int[,]' $Grid, $Grid
for ($i = 0; $i -lt $Grid; $i++) { for ($j = 0; $j -lt $Grid; $j++) { $zmax[$i,$j] = -1e9 } }

function ToCell([double]$w) { $c = [int](($w + $script:Half) / $script:cell); if ($c -lt 0) { return 0 }; if ($c -ge $script:Grid) { return $script:Grid - 1 }; return $c }

function FillTri([double]$x0,[double]$y0,[double]$z0, [double]$x1,[double]$y1,[double]$z1, [double]$x2,[double]$y2,[double]$z2) {
  $c0 = ToCell ([Math]::Min($x0, [Math]::Min($x1,$x2))); $c1 = ToCell ([Math]::Max($x0, [Math]::Max($x1,$x2)))
  $r0 = ToCell ([Math]::Min($y0, [Math]::Min($y1,$y2))); $r1 = ToCell ([Math]::Max($y0, [Math]::Max($y1,$y2)))
  $zA = [Math]::Max($z0, [Math]::Max($z1,$z2))
  for ($r = $r0; $r -le $r1; $r++) { for ($c = $c0; $c -le $c1; $c++) {
    if ($zA -gt $script:zmax[$c,$r]) { $script:zmax[$c,$r] = $zA }
    $script:cnt[$c,$r] = $script:cnt[$c,$r] + 1
  } }
}

$script:Half = $Half; $script:Grid = $Grid
$meshes = New-Object System.Collections.Generic.List[object]

function Walk([int]$s, [int]$e) {
  $p = $s
  while ($p + 8 -le $e) {
    $cid = U32 $b $p; $raw = U32 $b ($p + 4); $size = $raw -band 0x7FFFFFFF; $data = $p + 8
    if ($size -le 0 -or ($data + $size) -gt $e) { break }
    if ($cid -eq 0x00 -and ($raw -band 0x80000000)) {
      $nm = ''; $verts = $null; $tris = $null; $vc = 0; $tc = 0; $minZ = 9e9; $maxZ = -9e9
      $q = $data
      while ($q + 8 -le ($data + $size)) {
        $c2 = U32 $b $q; $r2 = U32 $b ($q + 4); $s2 = $r2 -band 0x7FFFFFFF; $d2 = $q + 8
        if ($s2 -le 0 -or ($d2 + $s2) -gt ($data + $size)) { break }
        if ($c2 -eq 0x1F) { $nm = Str $b ($d2+8) 16; $minZ = F32 $b ($d2+84); $maxZ = F32 $b ($d2+96) }
        if ($c2 -eq 0x02) { $verts = $d2; $vc = [int]($s2/12) }
        if ($c2 -eq 0x20) { $tris = $d2; $tc = [int]($s2/32) }
        $q = $d2 + $s2
      }
      $meshes.Add([pscustomobject]@{ Name=$nm; Verts=$vc; Tris=$tc; MinZ=$minZ; MaxZ=$maxZ })
      if ($verts -and $tris -and $maxZ -ge $MinZ) {
        # cache vertex positions
        $vx = New-Object 'double[]' $vc; $vy = New-Object 'double[]' $vc; $vz = New-Object 'double[]' $vc
        for ($i = 0; $i -lt $vc; $i++) {
          $vx[$i] = F32 $b ($verts + $i*12); $vy[$i] = F32 $b ($verts + $i*12 + 4); $vz[$i] = F32 $b ($verts + $i*12 + 8)
        }
        for ($t = 0; $t -lt $tc; $t++) {
          $o = $tris + $t*32
          $i0 = U32 $b $o; $i1 = U32 $b ($o+4); $i2 = U32 $b ($o+8)
          FillTri $vx[$i0] $vy[$i0] $vz[$i0] $vx[$i1] $vy[$i1] $vz[$i1] $vx[$i2] $vy[$i2] $vz[$i2]
        }
      }
    }
    elseif ($raw -band 0x80000000) { Walk $data ($data + $size) }
    $p = $data + $size
  }
}
Walk 0 $b.Length

'FILE ' + (Split-Path $Path -Leaf) + "  grid $Grid cell=$([math]::Round($cell,2)) over +/-$Half"
'  X across (left = -Half), Y down.  digit = max triangle Z / 10 (9 = >=90), . = no triangle'
$hdr = '      '
for ($c = 0; $c -lt $Grid; $c += 4) { $hdr += ('{0,-4}' -f [int](-$Half + $c*$cell)) }
$hdr
for ($r = 0; $r -lt $Grid; $r++) {
  $line = '{0,5} ' -f [int](-$Half + $r*$cell)
  for ($c = 0; $c -lt $Grid; $c++) {
    if ($cnt[$c,$r] -eq 0) { $line += '.' }
    else { $d = [int]($zmax[$c,$r] / 10.0); if ($d -gt 9) { $d = 9 }; if ($d -lt 0) { $d = 0 }; $line += [string]$d }
  }
  $line
}
''
'--- meshes (height desc) ---'
$meshes | Sort-Object -Property @{Expression='MaxZ'; Descending=$true} | ForEach-Object {
  '  {0,-18} tris={1,-6} Z {2:0.0} .. {3:0.0}' -f $_.Name, $_.Tris, $_.MinZ, $_.MaxZ
}
''
'--- highest point per quadrant of the footprint ---'
