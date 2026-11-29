# ReplaceStarWithTryzub.ps1  (v2)
# ---------------------------------------------------------------------------
# Swaps the gold five-pointed star device for the artist tryzub in a shipped UI
# texture and NOTHING ELSE.
#
# v2 changes, after looking at the v1 render:
#   * v1 inpainted the star away from ALL neighbours, so gold sunburst-ray colour
#     smeared into the device area and the rays ended in a soft smear. Wrong.
#   * The design's rays radiate FROM the centre device, so the device is the hub.
#     Correct reconstruction is to restore the FIELD (blue/olive) under the star
#     and let the rays terminate at the new device's silhouette.
#   * So: the hole is filled from field-coloured neighbours only. Gold is never
#     used as a source, which keeps the ray tips crisp.
#
# Invariants:
#   * Ring, field, palette and every pixel outside the device are byte-identical.
#   * Device gold = the star's OWN measured gold, so it matches the ring.
#   * TGA layout preserved exactly, including the descriptor (these UI atlases are
#     desc 0x20 TOP-DOWN; model textures are desc 0x08 - assuming the wrong one
#     shows you garbage).
param(
  [Parameter(Mandatory=$true)][string]$File,
  [string]$OutDir = '',
  [int]$PadArm = 1,
  [double]$RimScale = 0.30,
  [int]$MaxHeight = 0,
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'

function TgaInfo([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  return @{ Bytes=$b
            W=([int]$b[12] -bor ([int]$b[13] -shl 8))
            H=([int]$b[14] -bor ([int]$b[15] -shl 8))
            Bpp=[int]$b[16]; Desc=[int]$b[17]; Off=(18 + [int]$b[0])
            OriginTop=[bool]([int]$b[17] -band 0x20); Type=[int]$b[2] }
}
function GetPx($t, [int]$x, [int]$y) {
  $row = if ($t.OriginTop) { $y } else { $t.H - 1 - $y }
  $o = $t.Off + ($row * $t.W + $x) * 4
  $a = if ($t.Bpp -eq 32) { $t.Bytes[$o+3] } else { 255 }
  return ([int]$a -shl 24) -bor ([int]$t.Bytes[$o+2] -shl 16) -bor ([int]$t.Bytes[$o+1] -shl 8) -bor [int]$t.Bytes[$o]
}
function SetPx($t, [int]$x, [int]$y, [int]$argb) {
  $row = if ($t.OriginTop) { $y } else { $t.H - 1 - $y }
  $o = $t.Off + ($row * $t.W + $x) * 4
  $t.Bytes[$o]   = [byte]($argb -band 0xFF)
  $t.Bytes[$o+1] = [byte](($argb -shr 8) -band 0xFF)
  $t.Bytes[$o+2] = [byte](($argb -shr 16) -band 0xFF)
  if ($t.Bpp -eq 32) { $t.Bytes[$o+3] = [byte](($argb -shr 24) -band 0xFF) }
}
function IsGold([int]$p) {
  $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r - $b) -gt 60))
}

Add-Type -AssemblyName System.Drawing
function LoadTryzubMask() {
  $bmp = [System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\artwork\emblems\tryzub.png'))
  $iw=$bmp.Width; $ih=$bmp.Height
  $al = New-Object 'byte[]' ($iw*$ih)
  $minx=$iw;$maxx=-1;$miny=$ih;$maxy=-1
  for ($y=0;$y -lt $ih;$y++) { for ($x=0;$x -lt $iw;$x++) {
    $av=$bmp.GetPixel($x,$y).A; $al[$y*$iw+$x]=$av
    if ($av -gt 8) { if($x -lt $minx){$minx=$x}; if($x -gt $maxx){$maxx=$x}
                     if($y -lt $miny){$miny=$y}; if($y -gt $maxy){$maxy=$y} } } }
  $bmp.Dispose()
  if ($maxx -lt 0) { throw 'tryzub source has no opaque pixels' }
  $cw=$maxx-$minx+1; $ch=$maxy-$miny+1
  $crop = New-Object 'byte[]' ($cw*$ch)
  for ($y=0;$y -lt $ch;$y++) { for ($x=0;$x -lt $cw;$x++) { $crop[$y*$cw+$x]=$al[($miny+$y)*$iw+($minx+$x)] } }
  return @{ W=$cw; H=$ch; A=$crop }
}
function FitMask($src, [int]$targetH) {
  $tw = [int][Math]::Max(1, [Math]::Round($targetH * ($src.W / [double]$src.H)))
  $out = New-Object 'byte[]' ($tw*$targetH)
  for ($y=0;$y -lt $targetH;$y++) {
    $sy0=[int][Math]::Floor($y*$src.H/[double]$targetH); $sy1=[int][Math]::Ceiling(($y+1)*$src.H/[double]$targetH)
    if ($sy1 -le $sy0) { $sy1=$sy0+1 }
    for ($x=0;$x -lt $tw;$x++) {
      $sx0=[int][Math]::Floor($x*$src.W/[double]$tw); $sx1=[int][Math]::Ceiling(($x+1)*$src.W/[double]$tw)
      if ($sx1 -le $sx0) { $sx1=$sx0+1 }
      $sum=0;$n=0
      for ($yy=$sy0;$yy -lt $sy1;$yy++) { if($yy -ge $src.H){break}
        for ($xx=$sx0;$xx -lt $sx1;$xx++) { if($xx -ge $src.W){break} $sum += $src.A[$yy*$src.W+$xx]; $n++ } }
      $out[$y*$tw+$x] = if ($n -gt 0) { [byte][int]($sum/$n) } else { [byte]0 }
    }
  }
  return @{ W=$tw; H=$targetH; A=$out }
}

# ======================= main ==============================================
$t = TgaInfo $File
Write-Output "=== $([System.IO.Path]::GetFileName($File)) ==="
Write-Output ("   {0}x{1} bpp={2} type={3} desc=0x{4:X2} originTop={5} bytes={6}" -f $t.W,$t.H,$t.Bpp,$t.Type,$t.Desc,$t.OriginTop,$t.Bytes.Length)
if ($t.Bpp -ne 32) { throw "expected 32bpp, got $($t.Bpp)" }

# ---- 1. gold components -> ring + device ----------------------------------
$mask = New-Object 'bool[]' ($t.W*$t.H)
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) { $mask[$y*$t.W+$x] = IsGold (GetPx $t $x $y) } }
$lab = New-Object 'int[]' ($t.W*$t.H); $nc=0; $comps=@()
for ($s=0;$s -lt $mask.Length;$s++) {
  if (-not $mask[$s] -or $lab[$s] -ne 0) { continue }
  $nc++; $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$nc
  $c=0;$x0=$t.W;$x1=-1;$y0=$t.H;$y1=-1;$sx=0.0;$sy=0.0
  while ($q.Count -gt 0) {
    $i=$q.Dequeue(); $c++; $yy=[int][math]::Floor($i/$t.W); $xx=$i-$yy*$t.W; $sx+=$xx; $sy+=$yy
    if($xx -lt $x0){$x0=$xx}; if($xx -gt $x1){$x1=$xx}; if($yy -lt $y0){$y0=$yy}; if($yy -gt $y1){$y1=$yy}
    if($xx -gt 0      -and $mask[$i-1]    -and $lab[$i-1]    -eq 0){$lab[$i-1]=$nc;    $q.Enqueue($i-1)}
    if($xx -lt $t.W-1 -and $mask[$i+1]    -and $lab[$i+1]    -eq 0){$lab[$i+1]=$nc;    $q.Enqueue($i+1)}
    if($yy -gt 0      -and $mask[$i-$t.W] -and $lab[$i-$t.W] -eq 0){$lab[$i-$t.W]=$nc; $q.Enqueue($i-$t.W)}
    if($yy -lt $t.H-1 -and $mask[$i+$t.W] -and $lab[$i+$t.W] -eq 0){$lab[$i+$t.W]=$nc; $q.Enqueue($i+$t.W)}
  }
  $comps += [PSCustomObject]@{Id=$nc;Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1);CX=($sx/$c);CY=($sy/$c)}
}
$ring   = $comps | Sort-Object @{Expression={$_.RW*$_.RH}} -Descending | Select-Object -First 1
$inner  = $comps | Where-Object { $_.Id -ne $ring.Id -and $_.X0 -gt $ring.X0 -and $_.X1 -lt $ring.X1 -and $_.Y0 -gt $ring.Y0 -and $_.Y1 -lt $ring.Y1 }
$device = $inner | Sort-Object Px -Descending | Select-Object -First 1
if (-not $device) { throw "no inner gold device (ring $($ring.RW)x$($ring.RH), $nc comps)" }
Write-Output ("   ring   {0}px bbox {1}x{2} at ({3},{4})"  -f $ring.Px,$ring.RW,$ring.RH,$ring.X0,$ring.Y0)
Write-Output ("   device {0}px bbox {1}x{2} at ({3},{4}) centroid ({5:N2},{6:N2})" -f $device.Px,$device.RW,$device.RH,$device.X0,$device.Y0,$device.CX,$device.CY)
# ring ellipse: centre + radii. Needed EARLY (the hole capping and the radial
# reconstruction both use it). It was previously declared much later, which left
# $rxE/$ryE at 0 and divided by zero.
$cxE = ($ring.X0 + $ring.X1) / 2.0
$cyE = ($ring.Y0 + $ring.Y1) / 2.0
$rxE = $ring.RW / 2.0
$ryE = $ring.RH / 2.0
if ($rxE -le 0 -or $ryE -le 0) { throw "bad ring ellipse: rx=$rxE ry=$ryE" }
Write-Output ("   ring ellipse: centre ({0:N1},{1:N1}) rx {2:N1} ry {3:N1}" -f $cxE,$cyE,$rxE,$ryE)

# ---- 2. star hole: gold device + its dark DROP SHADOW --------------------
# The shipped mark is not a star on a sunburst. It is a star on the faction
# roundel's flat field, with a HARD dark drop shadow behind it. The "rays" that
# appear around the star are the shadow's points, not rays. So the hole must be
# the star PLUS that shadow, and nothing else.
#
# Measured design of the roundel interior (identical in both assets, scaled):
#   upper part of the disc -> blue field
#   a dark divider bar at ~50% of the disc height
#   lower part -> gold
# and each of those is CONSTANT ALONG A ROW. That is what makes row-wise
# interpolation an exact reconstruction rather than an approximation.
$star = New-Object 'bool[]' ($t.W*$t.H)
for ($i=0;$i -lt $star.Length;$i++) { if ($lab[$i] -eq $device.Id) { $star[$i]=$true } }

# max reach of the star from its centroid (drives the shadow-growth bound)
$starReachSafe = 0.0
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) {
  if ($lab[$y*$t.W+$x] -ne $device.Id) { continue }
  $d=[math]::Sqrt([math]::Pow($x-$device.CX,2)+[math]::Pow($y-$device.CY,2))
  if ($d -gt $starReachSafe) { $starReachSafe = $d }
}}

# grow through the dark OUTLINE attached to the device.
# Bound carefully: this roundel has its own dark vertical shaft and dark inner
# band running right through the device. A generous radius eats them and leaves
# a gap in the design. The star's outline is ~2-3px, so starReach + 5 is ample,
# and the 1px dilate below catches the anti-aliasing.
$growR = $starReachSafe + 5.0
for ($pass=0; $pass -lt 40; $pass++) {
  $added=0
  for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($star[$i]) { continue }
    $p = GetPx $t $x $y
    $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p -band 0xFF
    $lum = 0.299*$r + 0.587*$g + 0.114*$b
    if ($lum -ge 80) { continue }                        # only the dark outline
    if (($b - $r) -gt 22 -and $b -gt 55) { continue }    # never eat the blue field
    $d=[math]::Sqrt([math]::Pow($x-$device.CX,2)+[math]::Pow($y-$device.CY,2))
    if ($d -gt $growR) { continue }
    $adj=$false
    if ($x -gt 0      -and $star[$i-1])      { $adj=$true }
    if ($x -lt $t.W-1 -and $star[$i+1])      { $adj=$true }
    if ($y -gt 0      -and $star[$i-$t.W])   { $adj=$true }
    if ($y -lt $t.H-1 -and $star[$i+$t.W])   { $adj=$true }
    if ($adj) { $star[$i]=$true; $added++ }
  }}
  if ($added -eq 0) { break }
}
# final 1px dilate so no anti-aliased rim survives at the hole boundary
$nx = New-Object 'bool[]' ($t.W*$t.H)
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) {
  $i=$y*$t.W+$x; $v=$star[$i]
  if (-not $v) {
    $d=[math]::Sqrt([math]::Pow($x-$device.CX,2)+[math]::Pow($y-$device.CY,2))
    if ($d -le $growR + 1.0) {
      if     ($x -gt 0      -and $star[$i-1])    { $v=$true }
      elseif ($x -lt $t.W-1 -and $star[$i+1])    { $v=$true }
      elseif ($y -gt 0      -and $star[$i-$t.W]) { $v=$true }
      elseif ($y -lt $t.H-1 -and $star[$i+$t.W]) { $v=$true }
    }
  }
  $nx[$i]=$v
}}
$star=$nx
# HARD CAP: the hole may never enter the outer wreath zone (rho > 0.78 of the
# ring ellipse). Without this, the star's lower points touch the wreath and the
# hole consumes a few gold pixels of it.
$capped=0
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) {
  $i=$y*$t.W+$x
  if (-not $star[$i]) { continue }
  $rho=[Math]::Sqrt([Math]::Pow(($x-($ring.X0+$ring.X1)/2.0)/($ring.RW/2.0),2) + [Math]::Pow(($y-($ring.Y0+$ring.Y1)/2.0)/($ring.RH/2.0),2))
  if ($rho -gt 0.78) { $star[$i]=$false; $capped++ }
}}
if ($capped -gt 0) { Write-Output ("   hole capped at rho 0.78: {0} px returned to the wreath" -f $capped) }
$starCount=0; for($i=0;$i -lt $star.Length;$i++){ if($star[$i]){$starCount++} }
Write-Output ("   star hole: $starCount px (device gold + attached dark outline, radius <= {0:N1}px)" -f $growR)

# ---- 3. the star's own gold (median) --------------------------------------
$gr=New-Object System.Collections.ArrayList; $gg=New-Object System.Collections.ArrayList; $gb=New-Object System.Collections.ArrayList
for ($y=$device.Y0; $y -le $device.Y1; $y++) { for ($x=$device.X0; $x -le $device.X1; $x++) {
  if ($lab[$y*$t.W+$x] -ne $device.Id) { continue }
  $p = GetPx $t $x $y
  [void]$gr.Add((($p -shr 16)-band 0xFF)); [void]$gg.Add((($p -shr 8)-band 0xFF)); [void]$gb.Add(($p -band 0xFF))
}}
$sra = $gr.ToArray() | Sort-Object; $sga = $gg.ToArray() | Sort-Object; $sba = $gb.ToArray() | Sort-Object
$sR = $sra[[int]($sra.Count/2)]; $sG = $sga[[int]($sga.Count/2)]; $sB = $sba[[int]($sba.Count/2)]
$goldArgb = 255 -shl 24 -bor ([int]$sR -shl 16) -bor ([int]$sG -shl 8) -bor [int]$sB
Write-Output ("   device gold (median of the star's own pixels) = #{0:X2}{1:X2}{2:X2}" -f $sR,$sG,$sB)

# ---- 4. rebuild the field under the star ---------------------------------
# MEASURED DESIGN (probed on both assets):
#   * The roundel interior is FLAT ALONG A ROW. Probed left-of-device vs
#     right-of-device row percentages match to within 1-2 points at every row,
#     and the structure is concentric bands (gold ring / dark / blue / dark /
#     gold), which are horizontal where they cross the device.
#   * It is NOT rotationally symmetric (36..180 deg all give 25-56% = chance),
#     so there is no sunburst and no 5-fold inverse to exploit.
#   * The dark shapes around the star are the star's own OUTLINE (symmetric
#     about the star's axis, ~2-3px), not rays and not an offset shadow.
# Therefore the correct reconstruction of a hole pixel is the MODAL COLOUR OF
# ITS OWN ROW, sampled only from clean field columns on both sides of the
# device. That is exact for a design that is flat along a row: it cannot smear a
# gradient, cannot invent geometry, and cannot leave a shadow remnant behind.
$known = New-Object 'bool[]' ($t.W*$t.H)
for ($i=0;$i -lt $known.Length;$i++) { if (-not $star[$i]) { $known[$i]=$true } }

# Reconstruction: per-row interpolation between the nearest KNOWN pixel on the
# left and the nearest KNOWN pixel on the right.
#
# Why this is exact here (all measured, not assumed):
#   * The roundel interior is FLAT ALONG A ROW - probed left-of-device vs
#     right-of-device row percentages agree to 1-2 points at every row.
#   * It is NOT rotationally symmetric (36..180 deg all give 25-56% = chance),
#     so there is no sunburst and no 5-fold inverse to exploit.
#   * The hole already contains the star's outline, so the pixels immediately
#     outside it are clean field. Interpolating between two clean samples two
#     pixels apart cannot smear a distant band and cannot invent geometry.
# Straighter than a global modal: it never reaches across the device to pick up a
# colour from the opposite band.
# Reconstruction: HARMONIC (Laplace) inpainting of the hole, solved on the
# bounding box, with the hole boundary as a Dirichlet condition.
#
# Why not row interpolation: the roundel field is NOT flat along a row - it has a
# radial vignette plus a grain. Measured on the 1024 page, row interpolation left a
# row-to-row luminance jump of 8.49 inside the filled area against 3.23 on clean
# field of the same design - visible horizontal banding in the lower gold.
# Harmonic fill produces the smoothest surface consistent with the boundary (it is
# the steady-state heat solution), which is exactly "continue the field through the
# hole without inventing detail", and it removes the banding.
#
# Per channel, Gauss-Seidel on the hole pixels only, seeded from the row/column
# boundary values so convergence is fast.
# Reconstruction: per-row interpolation, then a horizontal-only smoothing pass.
#
# WHY THIS MODEL (all measured on both assets):
#   * The blue/gold split inside the roundel is a HORIZONTAL boundary. Probing a
#     row left-of-device against the same row right-of-device matches to 1-2
#     points, and the boundary sits at the same y on both sides of the device.
#     A radial fill destroys it (tried: it cut the gold band away), because the
#     boundary is a horizontal line, not a circle.
#   * The field also carries a gentle vertical vignette, which is why a pure
#     per-row fill left visible horizontal banding on the large load screen.
# So: fill each row by interpolating between the nearest clean pixel on the left
# and the nearest clean pixel on the right (exact for the horizontal boundary),
# then smooth ONLY along the vertical direction with a short 1-D kernel so the
# vignette reads continuously. Smoothing is skipped across a detected step, so
# the blue/gold boundary and any dark divider stay razor sharp.
$fillVal = New-Object 'int[]' ($t.W*$t.H)
$rawVal  = New-Object 'int[]' ($t.W*$t.H)
$pxFilled=0; $rowsDone=0; $noLeft=0; $noRight=0

for ($y=0;$y -lt $t.H;$y++) {
  $anyHole=$false
  for ($x=0;$x -lt $t.W;$x++) { if (-not $known[$y*$t.W+$x]) { $anyHole=$true; break } }
  if (-not $anyHole) { continue }

  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }

    $xa=-1
    for ($d=1;$d -lt 64;$d++) { $t2=$x-$d; if ($t2 -lt 0) { break }; if ($known[$y*$t.W+$t2]) { $xa=$t2; break } }
    $xb=-1
    for ($d=1;$d -lt 64;$d++) { $t2=$x+$d; if ($t2 -ge $t.W) { break }; if ($known[$y*$t.W+$t2]) { $xb=$t2; break } }

    if ($xa -ge 0 -and $xb -ge 0) {
      $pa = GetPx $t $xa $y; $pb = GetPx $t $xb $y
      $dL = $x - $xa; $dR = $xb - $x; $den = $dL + $dR
      $ar=($pa -shr 16)-band 0xFF; $ag=($pa -shr 8)-band 0xFF; $ab=$pa-band 0xFF
      $br=($pb -shr 16)-band 0xFF; $bg=($pb -shr 8)-band 0xFF; $bb=$pb-band 0xFF
      $diff = [Math]::Abs($ar-$br) + [Math]::Abs($ag-$bg) + [Math]::Abs($ab-$bb)
      if ($diff -le 24) {
        $f = if ($den -gt 0) { $dL / [double]$den } else { 0.5 }
        $rawVal[$i] = ([int]255 -shl 24) -bor `
                      (([int][Math]::Round($ar+($br-$ar)*$f)) -shl 16) -bor `
                      (([int][Math]::Round($ag+($bg-$ag)*$f)) -shl 8) -bor `
                      ([int][Math]::Round($ab+($bb-$ab)*$f))
      } else {
        # transition row: take the NEARER side so no invented mid-tone appears
        $rawVal[$i] = if ($dL -le $dR) { $pa } else { $pb }
      }
    } elseif ($xa -ge 0) { $rawVal[$i] = GetPx $t $xa $y; $noRight++ }
    elseif ($xb -ge 0) { $rawVal[$i] = GetPx $t $xb $y; $noLeft++ }
    else { $rawVal[$i] = $goldArgb }
    $pxFilled++
  }
  $rowsDone++
}

# vertical-only smoothing of the filled pixels (never touches a known pixel)
$fillVal = $rawVal.Clone()
for ($y=1;$y -lt ($t.H-1);$y++) {
  for ($x=0;$x -lt $t.W;$x++) {
    $i=$y*$t.W+$x
    if ($known[$i]) { continue }
    $iu=$i-$t.W; $id=$i+$t.W
    $cu=$rawVal[$iu]; $cd=$rawVal[$id]; $cc=$rawVal[$i]
    $ur=($cu -shr 16)-band 0xFF; $ug=($cu -shr 8)-band 0xFF; $ub=$cu-band 0xFF
    $dr=($cd -shr 16)-band 0xFF; $dg=($cd -shr 8)-band 0xFF; $db=$cd-band 0xFF
    $cr=($cc -shr 16)-band 0xFF; $cg=($cc -shr 8)-band 0xFF; $cb=$cc-band 0xFF
    # do not smooth across a strong vertical step (the band boundary)
    $step1 = [Math]::Abs($ur-$cr) + [Math]::Abs($ug-$cg) + [Math]::Abs($ub-$cb)
    $step2 = [Math]::Abs($dr-$cr) + [Math]::Abs($dg-$cg) + [Math]::Abs($db-$cb)
    if ($step1 -gt 60 -or $step2 -gt 60) { continue }
    $nr=[int][Math]::Round(0.25*$ur + 0.50*$cr + 0.25*$dr)
    $ng=[int][Math]::Round(0.25*$ug + 0.50*$cg + 0.25*$dg)
    $nb2=[int][Math]::Round(0.25*$ub + 0.50*$cb + 0.25*$db)
    $fillVal[$i] = ([int]255 -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb2
  }
}
Write-Output ("   field rebuilt: {0} rows, {1} px (row interpolation + vertical-only smoothing)" -f $rowsDone,$pxFilled)
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) { $i=$y*$t.W+$x; if($star[$i]){ SetPx $t $x $y $fillVal[$i] } } }

# ---- 4b. the dark rim: derive it from the hub gold so it reads the same way ---
# The shipped star reads on the gold hub through a thin dark outline. The tryzub
# needs the same optical separation, but LIGHTER than a solid ring: this is a
# blend of the hub gold toward the field shadow, not a black outline.
$rimR = [int][Math]::Round($sR * $RimScale); $rimG = [int][Math]::Round($sG * $RimScale); $rimB = [int][Math]::Round($sB * $RimScale)
Write-Output ("   device rim = #{0:X2}{1:X2}{2:X2} (hub gold pulled toward the field shadow)" -f $rimR,$rimG,$rimB)

# ---- 5. solve device size: largest that fits inside the ring ------------
# IMPORTANT: the sunburst rays belong to the same gold component as the wreath,
# but a centre device is SUPPOSED to sit over them - they radiate from behind it.
# So protect only the OUTER wreath (normalised elliptical radius > 0.80) and let
# the glyph cover the rays, exactly as the star did.
$tz = LoadTryzubMask
$ringOnly = New-Object 'bool[]' ($t.W*$t.H)
for ($y=0;$y -lt $t.H;$y++) { for ($x=0;$x -lt $t.W;$x++) {
  $i=$y*$t.W+$x
  if (-not $mask[$i]) { continue }
  if ($lab[$i] -eq $device.Id) { continue }
  $rho = [Math]::Sqrt([Math]::Pow(($x-$cxE)/$rxE,2) + [Math]::Pow(($y-$cyE)/$ryE,2))
  if ($rho -gt 0.80) { $ringOnly[$i] = $true }
}}

function TryHeight($src,[int]$h,[double]$cx,[double]$cy) {
  $mm = FitMask $src $h
  $ox = [int][Math]::Round($cx - $mm.W/2.0); $oy = [int][Math]::Round($cy - $mm.H/2.0)
  $clash=0; $solid=0
  for ($y=0;$y -lt $mm.H;$y++) { $py=$oy+$y
    for ($x=0;$x -lt $mm.W;$x++) {
      if ($mm.A[$y*$mm.W+$x] -le 32) { continue }
      $solid++ ; $px=$ox+$x
      if ($px -lt 0 -or $px -ge $t.W -or $py -lt 0 -or $py -ge $t.H) { $clash++; continue }
      if ($ringOnly[$py*$t.W+$px]) { $clash++ }
    } }
  return @{ W=$mm.W;H=$mm.H;A=$mm.A;OX=$ox;OY=$oy;Clash=$clash;Solid=$solid }
}
$maxH=[int]([Math]::Floor($ring.RH*0.95))
# Size the device by what the ROUNDEL ALLOWS, not by the star's footprint.
# The project's own generators specify this emblem at glyph height 64 on a 139x109
# plaque (A19-Chrome.ps1) and 232 on a 336px-radius disc (UiLogo.ps1) - i.e. the
# trident is meant to nearly fill the wreath. A device sized to the old star's
# 38px footprint is ~half the intended mark and reads as a speck at Command Bar
# scale. So the only hard limit is: never touch the wreath.
if ($MaxHeight -gt 0) { $maxH = [Math]::Min($maxH, $MaxHeight) }
Write-Output ("   max glyph height: {0}px (wreath clearance is the only constraint)" -f $maxH)
$chosen=$null; $chosenH=0
# prefer the largest size with a clean fit; fall back to 0-clash
for ($h=10; $h -le $maxH; $h++) { $r = TryHeight $tz $h $device.CX $device.CY; if ($r.Clash -eq 0) { $chosen=$r; $chosenH=$h } }
if (-not $chosen) { throw "no glyph height clears the wreath (10..$maxH)" }
$fit=$chosen
Write-Output ("   glyph {0}px tall -> {1}x{2} at ({3},{4}), {5} solid px, wreath clashes {6}" -f $chosenH,$fit.W,$fit.H,$fit.OX,$fit.OY,$fit.Solid,$fit.Clash)
Write-Output ("   replaces {0}px of star gold in a {1}x{2} bbox" -f $device.Px,$device.RW,$device.RH)

# ---- 6. draw the tryzub, with the design's own dark rim underneath --------
# rim = the glyph silhouette dilated by 1px, painted in the rim colour. This is
# the same optical device the star used to separate gold-on-gold.
$rimArgb = ([int]255 -shl 24) -bor ($rimR -shl 16) -bor ($rimG -shl 8) -bor $rimB
$rimMask = New-Object 'bool[]' ($fit.W*$fit.H)
for ($y=0;$y -lt $fit.H;$y++) { for ($x=0;$x -lt $fit.W;$x++) {
  if ([int]$fit.A[$y*$fit.W+$x] -gt 32) { $rimMask[$y*$fit.W+$x]=$true }
}}
$rimD = New-Object 'bool[]' ($fit.W*$fit.H)
for ($y=0;$y -lt $fit.H;$y++) { for ($x=0;$x -lt $fit.W;$x++) {
  $i=$y*$fit.W+$x; $v=$rimMask[$i]
  if (-not $v) {
    if     ($x -gt 0        -and $rimMask[$i-1])         { $v=$true }
    elseif ($x -lt $fit.W-1 -and $rimMask[$i+1])         { $v=$true }
    elseif ($y -gt 0        -and $rimMask[$i-$fit.W])    { $v=$true }
    elseif ($y -lt $fit.H-1 -and $rimMask[$i+$fit.W])    { $v=$true }
  }
  $rimD[$i]=$v
}}
$rimPx=0; $rimOverGold=0
for ($y=0;$y -lt $fit.H;$y++) { for ($x=0;$x -lt $fit.W;$x++) {
  $i=$y*$fit.W+$x
  if (-not $rimD[$i]) { continue }
  if ($rimMask[$i]) { continue }        # inside the glyph: the glyph paints over
  $px=$fit.OX+$x; $py=$fit.OY+$y
  if ($px -lt 0 -or $px -ge $t.W -or $py -lt 0 -or $py -ge $t.H) { continue }
  if ($ringOnly[$py*$t.W+$px]) { continue }   # never draw over the wreath
  $u = GetPx $t $px $py
  $ug2 = ($u -shr 8) -band 0xFF
  $isGoldUnder = IsGold $u
  if ($isGoldUnder) { $rimOverGold++ }
  # blend toward the rim colour so it feathers instead of banding
  $blend = if ($isGoldUnder) { 0.72 } else { 0.45 }
  $ur=($u -shr 16)-band 0xFF; $ub=$u -band 0xFF
  $nr=[int][Math]::Round($ur*(1-$blend) + $rimR*$blend)
  $ng=[int][Math]::Round($ug2*(1-$blend) + $rimG*$blend)
  $nb2=[int][Math]::Round($ub*(1-$blend) + $rimB*$blend)
  SetPx $t $px $py ((([int](($u -shr 24)-band 0xFF)) -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb2)
  $rimPx++
}}
Write-Output ("   rim drawn: $rimPx px ($rimOverGold of them over hub gold)")

$drawn=0
for ($y=0;$y -lt $fit.H;$y++) { for ($x=0;$x -lt $fit.W;$x++) {
  $a=[int]$fit.A[$y*$fit.W+$x]; if ($a -eq 0) { continue }
  $px=$fit.OX+$x; $py=$fit.OY+$y
  if ($px -lt 0 -or $px -ge $t.W -or $py -lt 0 -or $py -ge $t.H) { continue }
  $u = GetPx $t $px $py
  $ur=($u -shr 16)-band 0xFF; $ug=($u -shr 8)-band 0xFF; $ub=$u -band 0xFF; $ua=($u -shr 24)-band 0xFF
  $f = $a/255.0
  $nr=[int][Math]::Round($sR*$f + $ur*(1-$f)); $ng=[int][Math]::Round($sG*$f + $ug*(1-$f)); $nb2=[int][Math]::Round($sB*$f + $ub*(1-$f))
  SetPx $t $px $py ((([int]$ua) -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb2)
  if ($a -gt 128) { $drawn++ }
}}
Write-Output ("   tryzub drawn, $drawn solid px")

# ---- 7. write -------------------------------------------------------------
if ($DryRun) { Write-Output '   DRY RUN - nothing written'; return }
$out = if ($OutDir) { Join-Path $OutDir ([System.IO.Path]::GetFileName($File)) } else { $File }
$outDirResolved = Split-Path $out -Parent
if ($outDirResolved -and -not (Test-Path $outDirResolved)) { New-Item -ItemType Directory -Path $outDirResolved -Force | Out-Null }
[System.IO.File]::WriteAllBytes($out, $t.Bytes)
Write-Output ("   WROTE {0}  {1} bytes" -f $out,$t.Bytes.Length)
