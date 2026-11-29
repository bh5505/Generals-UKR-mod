# R04-PoseMode.ps1 - try BOTH pose interpretations and render them, so the correct one is
# decided by looking rather than assumed:
#   mode=abs : anim channel values REPLACE the pivot bind T/Q
#   mode=del : anim channel values are DELTAS added to the bind T/Q (T added, Q multiplied)
param(
  [string]$Model = 'UKRI1REBEL.w3d',
  [string]$Anim = 'UIRGRD_STN',
  [string]$OutDir = 'mod\work\ui\render\r04posemode',
  [double]$Az = 210, [double]$El = 12, [double]$Fill = 0.94, [double]$Focal = 6.0
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$mp = Join-Path $w3d $Model

$md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp, '')
$n = $md.PivotParent.Length
Write-Host ('pivots=' + $n)
Write-Host ('want anim: ' + $Anim)
Write-Host ('have: ' + (@($md.AnimNames) -join ','))

# read channels ourselves for the wanted anim
function U32([byte[]]$d, [int]$o) { return ([int64]$d[$o]) -bor ([int64]$d[$o+1] -shl 8) -bor ([int64]$d[$o+2] -shl 16) -bor ([int64]$d[$o+3] -shl 24) }
function U16([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) }
function F32([byte[]]$d, [int]$o) { return [BitConverter]::ToSingle($d, $o) }
$b = [IO.File]::ReadAllBytes($mp)

# per-pivot anim frame0 values (default: bind)
$dT = New-Object 'double[]' ($n * 3)
$dQ = New-Object 'double[]' ($n * 4)
$has = New-Object 'bool[]' $n
for ($i = 0; $i -lt $n; $i++) { $dQ[$i*4+3] = 1.0 }
$pos = 0
while (($pos + 8) -le $b.Length) {
  $cid = U32 $b $pos; $raw = U32 $b ($pos + 4)
  $size = $raw -band 0x7FFFFFFFL; $data = $pos + 8; $cend = $data + $size
  if ($cend -gt $b.Length) { break }
  if ($cid -eq 0x200) {
    $p = $data; $nm = ''
    while (($p + 8) -le $cend) {
      $c2 = U32 $b $p; $s2 = (U32 $b ($p+4)) -band 0x7FFFFFFFL
      if ($c2 -eq 0x201) { $s=''; for ($k=0;$k -lt 16;$k++){ $ch=$b[$p+8+4+$k]; if($ch -eq 0){break}; $s += [char]$ch }; $nm = $s; break }
      $p = $p + 8 + $s2
    }
    if ($nm -eq $Anim) {
      $p = $data
      while (($p + 8) -le $cend) {
        $c2 = U32 $b $p; $s2 = (U32 $b ($p+4)) -band 0x7FFFFFFFL
        $d2 = $p + 8; $e2 = $d2 + $s2
        if ($e2 -gt $cend) { break }
        if ($c2 -eq 0x202) {
          $ff = U16 $b $d2; $lf = U16 $b ($d2+2); $vl = U16 $b ($d2+4); $fl = U16 $b ($d2+6); $pv = U16 $b ($d2+8)
          if (($lf - $ff + 1) * $vl * 4 + 12 -eq $s2 -and $pv -lt $n) {
            $has[$pv] = $true
            if ($fl -eq 0) { $dT[$pv*3] = F32 $b ($d2+12) }
            elseif ($fl -eq 1) { $dT[$pv*3+1] = F32 $b ($d2+12) }
            elseif ($fl -eq 2) { $dT[$pv*3+2] = F32 $b ($d2+12) }
            elseif ($fl -ge 3 -and $vl -ge 4) {
              $dQ[$pv*4] = F32 $b ($d2+12); $dQ[$pv*4+1] = F32 $b ($d2+16)
              $dQ[$pv*4+2] = F32 $b ($d2+20); $dQ[$pv*4+3] = F32 $b ($d2+24)
            }
          }
        }
        $p = $e2
      }
      break
    }
  }
  $pos = $cend
}
Write-Host ('pivots with anim channels: ' + (@(0..($n-1) | Where-Object { $has[$_] }).Count))
# add missing channels as bind-identity so untouched pivots stay put
for ($i = 0; $i -lt $n; $i++) { if (-not $has[$i]) { $dQ[$i*4+3] = 1.0 } }

# ---- build both pose matrices and stash them into the model, then render
function ChainPose([double[]]$T, [double[]]$Q) {
  return [W3DRenderLib.ModelData]::ChainWorld($md.PivotParent, $T[0..($n-1)], $T[$n..(2*$n-1)], $T[(2*$n)..(3*$n-1)],
    $Q[0..($n-1)], $Q[$n..(2*$n-1)], $Q[(2*$n)..(3*$n-1)], $Q[(3*$n)..(4*$n-1)])
}

# ABS: use anim values directly
$absT = $dT
$absQ = New-Object 'double[]' ($n*4)
for ($i = 0; $i -lt $n; $i++) {
  if ($has[$i]) { for ($k=0;$k -lt 4;$k++) { $absQ[$i*4+$k] = $dQ[$i*4+$k] } }
  else { $absQ[$i*4+3] = $md.PivotQW[$i]; $absQ[$i*4]=$md.PivotQX[$i]; $absQ[$i*4+1]=$md.PivotQY[$i]; $absQ[$i*4+2]=$md.PivotQZ[$i] }
}

# DEL: bind + delta
$delT = New-Object 'double[]' ($n*3)
for ($i = 0; $i -lt $n; $i++) {
  $delT[$i*3]   = $md.PivotPX[$i] + $dT[$i*3]
  $delT[$i*3+1] = $md.PivotPY[$i] + $dT[$i*3+1]
  $delT[$i*3+2] = $md.PivotPZ[$i] + $dT[$i*3+2]
}
$delQ = New-Object 'double[]' ($n*4)
for ($i = 0; $i -lt $n; $i++) {
  # bind * anim quaternion (Hamilton product), normalised
  $ax=$md.PivotQX[$i]; $ay=$md.PivotQY[$i]; $az=$md.PivotQZ[$i]; $aw=$md.PivotQW[$i]
  $bx=$dQ[$i*4]; $by=$dQ[$i*4+1]; $bz=$dQ[$i*4+2]; $bw=$dQ[$i*4+3]
  $qx = $aw*$bx + $ax*$bw + $ay*$bz - $az*$by
  $qy = $aw*$by - $ax*$bz + $ay*$bw + $az*$bx
  $qz = $aw*$bz + $ax*$by - $ay*$bx + $az*$bw
  $qw = $aw*$bw - $ax*$bx - $ay*$by - $az*$bz
  $l = [Math]::Sqrt($qx*$qx+$qy*$qy+$qz*$qz+$qw*$qw)
  if ($l -lt 1e-9) { $qx=0;$qy=0;$qz=0;$qw=1 } else { $qx/=$l;$qy/=$l;$qz/=$l;$qw/=$l }
  $delQ[$i*4]=$qx; $delQ[$i*4+1]=$qy; $delQ[$i*4+2]=$qz; $delQ[$i*4+3]=$qw
}

$absPose = ChainPose $absT $absQ
$delPose = ChainPose $delT $delQ

foreach ($mode in @('abs','del')) {
  $pose = $absPose
  if ($mode -eq 'del') { $pose = $delPose }
  $md.PosedWorld = $pose
  # verify the pose produces a sane bbox before rendering
  $md.ComputeWorldVerts()
  $mnz = 1e9; $mxz = -1e9; $mnx=1e9; $mxx=-1e9
  foreach ($me in $md.Meshes) { if (-not $me.Visible) { continue }; if (-not $me.WX) { continue }
    for ($i=0;$i -lt $me.WX.Length;$i++) {
      if ($me.WX[$i] -lt $mnx){$mnx=$me.WX[$i]}; if ($me.WX[$i] -gt $mxx){$mxx=$me.WX[$i]}
      if ($me.WZ[$i] -lt $mnz){$mnz=$me.WZ[$i]}; if ($me.WZ[$i] -gt $mxz){$mxz=$me.WZ[$i]} } }
  Write-Host ('{0}: bbox X {1:N2}..{2:N2}  Z {3:N2}..{4:N2}  height={5:N2}' -f $mode, $mnx, $mxx, $mnz, $mxz, ($mxz-$mnz))
  $md.PosedWorld = $null
}
