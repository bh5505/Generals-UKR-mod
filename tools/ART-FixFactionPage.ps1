# ART-FixFactionPage.ps1
# Replaces the star device on the load/score screen roundel (ukr_ui_factionpage.tga) with the
# tryzub. Ring, layout, palette, stripes and every pixel outside the device survive.
#
# The page carries the same roundel as ukr_cb_logo.tga at 4x, and the same problem: the star's
# cast shadow destroyed part of the ornament under it. The field is therefore reconstructed from
# the roundel's OWN surviving pixels ??? mirror partner across the vertical axis first (the disc is
# bilaterally symmetric, measured 95.9% agreement outside the device), then row interpolation.
#
# Usage: ART-FixFactionPage.ps1 [-DryRun] [-OutDir <dir>]
param(
  [string]$Src = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_factionpage.tga',
  [string]$OutDir = '',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSCommandPath
if (-not ('CBFix' -as [type]))  { Add-Type -Path @((Join-Path $here 'ART-StarLib.cs'), (Join-Path $here 'ART-CBLogoFix.cs')) -ReferencedAssemblies 'System.Drawing' }
if (-not ('RoundelFix' -as [type])) { Add-Type -Path (Join-Path $here 'ART-RoundelFix.cs') -ReferencedAssemblies 'System.Drawing' }

$img = [RoundelFix]::Load($Src)
Write-Output ("source {0}  {1}x{2} desc=0x{3:X2}" -f (Split-Path $Src -Leaf), $img.W, $img.H, $img.Desc)
$before = [byte[]]$img.P.Clone()

# ---- 1. components: ring = biggest bbox, device = biggest enclosed gold component
$lab = $null
$comps = $img.Components([ref]$lab)
$ring = $null; $bestArea = -1
foreach ($c in $comps) {
  $a = ($c[4]-$c[2]+1) * ($c[5]-$c[3]+1)
  if ($a -gt $bestArea) { $bestArea = $a; $ring = $c } }
Write-Output ("  ring id={0} px={1} bbox=({2},{3})..({4},{5}) {6}x{7}" -f $ring[0],$ring[1],$ring[2],$ring[3],$ring[4],$ring[5],($ring[4]-$ring[2]+1),($ring[5]-$ring[3]+1))

$dev = $null; $devN = -1
foreach ($c in $comps) {
  if ($c[0] -eq $ring[0]) { continue }
  if ($c[2] -le $ring[2] -or $c[4] -ge $ring[4] -or $c[3] -le $ring[3] -or $c[5] -ge $ring[5]) { continue }
  if ($c[1] -gt $devN) { $devN = $c[1]; $dev = $c } }
if (-not $dev) { Write-Output '  no enclosed device - ABORT'; exit 1 }
Write-Output ("  device id={0} px={1} bbox=({2},{3})..({4},{5}) {6}x{7}" -f $dev[0],$dev[1],$dev[2],$dev[3],$dev[4],$dev[5],($dev[4]-$dev[2]+1),($dev[5]-$dev[3]+1))

# ---- 2. device hole: the device gold + its attached dark shadow, bounded inside the ring
$dcx = 0.0; $dcy = 0.0
$hole = $img.DeviceHole($lab, $dev[0], $ring[2], $ring[3], $ring[4], $ring[5], [ref]$dcx, [ref]$dcy, 0.80)
$hc = 0; $hx0=$img.W; $hx1=-1; $hy0=$img.H; $hy1=-1
for ($y=0; $y -lt $img.H; $y++) { for ($x=0; $x -lt $img.W; $x++) { if ($hole[$y*$img.W+$x]) {
  $hc++; if($x -lt $hx0){$hx0=$x}; if($x -gt $hx1){$hx1=$x}; if($y -lt $hy0){$hy0=$y}; if($y -gt $hy1){$hy1=$y} } } }
Write-Output ("  hole {0} px bbox=({1},{2})..({3},{4}) {5}x{6}" -f $hc,$hx0,$hy0,$hx1,$hy1,($hx1-$hx0+1),($hy1-$hy0+1))

# ---- 3. reconstruct the field under the hole
$axisX = ($ring[2] + $ring[4]) / 2.0
$fromMirror = 0; $fromRow = 0; $fromBand = 0
$fill = $img.ReconstructField($hole, $axisX, [int[]]@($ring[2],$ring[3],$ring[4],$ring[5]), [ref]$fromMirror, [ref]$fromRow, [ref]$fromBand)
Write-Output ("  field rebuilt: {0} px mirror, {1} px row-interp, {2} px band" -f $fromMirror,$fromRow,$fromBand)
$img.ApplyFill($hole, $fill)

# ---- 4. ink: the ROUNDEL's gold, measured from the ring itself.
# The device component includes the star's dark cast shadow, so its median is a muddy green.
# The ring is the same gold the device must be, and it is unambiguous: sample all ring pixels.
$gr = New-Object System.Collections.ArrayList; $gg = New-Object System.Collections.ArrayList; $gb = New-Object System.Collections.ArrayList
for ($y=$ring[3]; $y -le $ring[5]; $y++) { for ($x=$ring[2]; $x -le $ring[4]; $x++) {
  $i = $y*$img.W + $x
  if ($lab[$i] -ne $ring[0]) { continue }
  $l = 0.299*$img.R($i) + 0.587*$img.G($i) + 0.114*$img.B($i)
  if ($l -lt 120) { continue }
  [void]$gr.Add($img.R($i)); [void]$gg.Add($img.G($i)); [void]$gb.Add($img.B($i)) } }
$sr = ($gr.ToArray()|Sort-Object)[[int]($gr.Count/2)]
$sg = ($gg.ToArray()|Sort-Object)[[int]($gg.Count/2)]
$sb = ($gb.ToArray()|Sort-Object)[[int]($gb.Count/2)]
Write-Output ("  ink #{0:X2}{1:X2}{2:X2} from {3} ring px (the roundel's own gold)" -f $sr,$sg,$sb,$gr.Count)

# ---- 5. glyph size: the tryzub should nearly fill the wreath, as the star did.
# Ring interior height gate: glyph <= 0.80 * ellipse inner height.
$ringH = $ring[5]-$ring[3]+1
$ringW = $ring[4]-$ring[2]+1
$glyphH = [int][Math]::Round($ringH * 0.56)
$gw = [int][Math]::Round($glyphH * 0.615)
if ($gw -gt ($ringW * 0.62)) { $gw = [int][Math]::Round($ringW * 0.62); $glyphH = [int][Math]::Round($gw / 0.615) }
$gcx = $axisX
$gcy = ($ring[3] + $ring[5]) / 2.0
Write-Output ("  glyph h={0} w={1} centre ({2:N1},{3:N1})" -f $glyphH,$gw,$gcx,$gcy)

# ---- 6. draw, with the dark separation rim the star used.
# The lower half of the roundel is gold, so a gold glyph alone would merge into it. The shipped
# star solved this with a dark drop shadow; a clean way to keep the same optical result is a
# dark outline in the roundel's OWN darkest field tone, drawn behind the glyph.
$darkR=0; $darkG=0; $darkB=0
$dl = New-Object System.Collections.ArrayList
for ($y=$ring[3]; $y -le $ring[5]; $y++) { for ($x=$ring[2]; $x -le $ring[4]; $x++) {
  $i = $y*$img.W + $x
  $l = 0.299*$img.R($i) + 0.587*$img.G($i) + 0.114*$img.B($i)
  if ($l -gt 60) { continue }
  [void]$dl.Add($i) } }
$ds = @($dl.ToArray() | Sort-Object { 0.299*$img.R($_) + 0.587*$img.G($_) + 0.114*$img.B($_) })
if ($ds.Count -gt 100) {
  $pick = @($ds | Select-Object -First ([int]($ds.Count*0.5)))
  $rr=New-Object System.Collections.ArrayList; $rg=New-Object System.Collections.ArrayList; $rb=New-Object System.Collections.ArrayList
  foreach ($q in $pick) { [void]$rr.Add($img.R($q)); [void]$rg.Add($img.G($q)); [void]$rb.Add($img.B($q)) }
  $darkR = ($rr.ToArray()|Sort-Object)[[int]($rr.Count/2)]
  $darkG = ($rg.ToArray()|Sort-Object)[[int]($rg.Count/2)]
  $darkB = ($rb.ToArray()|Sort-Object)[[int]($rb.Count/2)] }
Write-Output ("  rim #{0:X2}{1:X2}{2:X2} ({3}px)" -f $darkR,$darkG,$darkB,$rimR)

$ss = 3
$cov = [Tryzub]::Coverage($ringW, $ringH, $ring[2], $ring[3], $gcx, $gcy, $glyphH, $ss, ($glyphH -lt 40))
# The separation rim must sit OUTSIDE the glyph, not on top of it: the star's pushing the
# glyph's own strokes would eat the gaps between the tines, which is the one feature that makes
# a tryzub readable. So the glyph silhouette is dilated outward and the glyph is drawn on top.
$rimR = [Math]::Min(7, [Math]::Max(2, [int][Math]::Round($glyphH * 0.030)))
Write-Output ("  rim #{0:X2}{1:X2}{2:X2}, {3}px outward" -f $darkR,$darkG,$darkB,$rimR)
$rim = New-Object 'bool[]' ($ringW*$ringH)
for ($k=0; $k -lt $rim.Length; $k++) { if ($cov[$k] -gt 0.22) { $rim[$k]=$true } }
for ($d=0; $d -lt $rimR; $d++) {
  $nx = [bool[]]$rim.Clone()
  for ($y=1; $y -lt ($ringH-1); $y++) { for ($x=1; $x -lt ($ringW-1); $x++) {
    $k = $y*$ringW + $x
    if ($rim[$k]) { continue }
    if ($rim[$k-1] -or $rim[$k+1] -or $rim[$k-$ringW] -or $rim[$k+$ringW]) { $nx[$k]=$true } } }
  $rim = $nx }

$solid = 0
for ($y=$ring[3]; $y -le $ring[5]; $y++) { for ($x=$ring[2]; $x -le $ring[4]; $x++) {
  $k = ($y-$ring[3])*$ringW + ($x-$ring[2])
  $a = $cov[$k]
  $i = $y*$img.W + $x
  $ur = $img.R($i); $ug = $img.G($i); $ub = $img.B($i)
  # rim first, everywhere the glyph is not (so it never thins the glyph itself)
  if ($rim[$k] -and $a -le 0.30) {
    $img.P[$i*4]   = [byte][Math]::Round($darkB*0.94 + $ub*0.06)
    $img.P[$i*4+1] = [byte][Math]::Round($darkG*0.94 + $ug*0.06)
    $img.P[$i*4+2] = [byte][Math]::Round($darkR*0.94 + $ur*0.06)
    continue }
  if ($a -le 0.004) { continue }
  # the glyph keeps its own gold but is pulled 6% toward the rim at the edge for a painted look
  $edge = if ($a -lt 0.92) { ($a - 0.30) / 0.62 } else { 1.0 }
  if ($edge -lt 0) { $edge = 0 }
  $tr = $sr*$edge + $darkR*(1-$edge)
  $tg = $sg*$edge + $darkG*(1-$edge)
  $tb = $sb*$edge + $darkB*(1-$edge)
  $img.P[$i*4]     = [byte][Math]::Round($tb*$a + $ub*(1-$a))
  $img.P[$i*4+1]   = [byte][Math]::Round($tg*$a + $ug*(1-$a))
  $img.P[$i*4+2]   = [byte][Math]::Round($tr*$a + $ur*(1-$a))
  if ($a -gt 0.5) { $solid++ } } }
Write-Output ("  tryzub painted {0} solid px" -f $solid)

# ---- invariants
$changed=0; $alphaZero=0
$mask = New-Object 'bool[]' ($img.W*$img.H)
for ($y=$ring[3]; $y -le $ring[5]; $y++) { for ($x=$ring[2]; $x -le $ring[4]; $x++) { $mask[$y*$img.W+$x]=$true } }
$outside=0
for ($p=0; $p -lt $img.W*$img.H; $p++) {
  if ($img.P[$p*4+3] -eq 0) { $alphaZero++ }
  if (($img.P[$p*4] -ne $before[$p*4]) -or ($img.P[$p*4+1] -ne $before[$p*4+1]) -or ($img.P[$p*4+2] -ne $before[$p*4+2])) {
    $changed++
    if (-not $mask[$p]) { $outside++ } } }
Write-Output ("`n== invariants")
Write-Output ("  changed px              : {0}" -f $changed)
Write-Output ("  changed px OUTSIDE ring : {0}   (must be 0)" -f $outside)
Write-Output ("  alpha==0 px             : {0}   (must be 0)" -f $alphaZero)
if ($outside -ne 0) { Write-Output '  FAIL: touched pixels outside the roundel'; exit 1 }
if ($alphaZero -ne 0) { Write-Output '  FAIL: produced transparent pixels'; exit 1 }
if ($solid -lt [int]($ringW*$ringH*0.02)) { Write-Output "  FAIL: glyph did not draw ($solid px)"; exit 1 }

if ($DryRun) { Write-Output 'DRY RUN - nothing written'; return }
$out = if ($OutDir) { Join-Path $OutDir (Split-Path $Src -Leaf) } else { $Src }
$img.Save($out)
Write-Output ("WROTE {0}  {1} bytes  desc=0x{2:X2}" -f $out,(Get-Item $out).Length,$img.Desc)




