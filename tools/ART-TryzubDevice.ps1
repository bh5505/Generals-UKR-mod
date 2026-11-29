# ART-TryzubDevice.ps1 - replace the five-pointed star device with the tryzub, in place,
# inside a UI texture. Nothing outside the device + its dark outline is modified.
#
# MEASURED GEOMETRY (2026-11-29, ring as largest gold connected component):
#   ukr_cb_logo.tga        256x128  ring centre (70.00,54.50) rx 48.50 ry 39.00
#                                   device bbox (45,35)..(95,72)  51x38  @ centre (70,53.5)
#   ukr_ui_factionpage.tga 1024x1024 ring centre (398.50,297.00) rx 278.00 ry 213.50
#                                   device bbox (251,185)..(547,399) 297x215
#   The two are THE SAME ARTWORK: rx ratio is exactly 7.0000. So one generator serves both.
#
# THE DESIGN PROBLEM THIS SOLVES
#   The roundel is a Ukrainian FLAG field: blue upper half, a dark divider, gold lower half.
#   The star it carries is GOLD, and it reads across the gold lower band only because it has
#   a thick, symmetric dark outline. A naive tryzub swap fails in a specific, non-obvious
#   way: the tryzub's lower half (spine + crescent base) is also GOLD, so on the gold band it
#   merges with the wreath's own bottom ornament and the whole lower mark disappears - the
#   survivor reads as a bird, not a trident. Verified visually (mod\work\artdir\out1_view.png).
#   Therefore the rim is not decoration; it is what makes the glyph legible, and its weight
#   must match the star's (the star's outline is ~2.5-3 px at 1x).
#
# Parameters exist so the variants can be compared side by side instead of guessed:
#   -GlyphColor gold|dark|white
#   -ClampToBlue      keep the glyph entirely above the blue/gold divider (no merge risk)
#   -RimPx            0 = no rim; weight in 1x pixels, scaled by the image
#   -ClearOrnament    rebuild the wreath's bottom-centre gold ornament as plate
param(
  [Parameter(Mandatory=$true)][string]$File,
  [string]$OutDir = '',
  [string]$Cell = '',              # 'L,R,T,B' optional; default = auto device detect
  [string]$GlyphColor = 'gold',
  [switch]$ClampToBlue,
  [double]$RimPx = 2.2,
  [switch]$ClearOrnament,
  [double]$GlyphScale = 1.0,
  [switch]$DryRun,
  [double]$WreathRho = 0.86,
  [int]$Bold = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$ROOT = 'C:\Users\libby\Default Project'

# ---------------- TGA io (exact, byte-preserving) ----------------
function Load-Tga([string]$p) {
  $bytes = [IO.File]::ReadAllBytes($p)
  $w = [int]$bytes[12] -bor ([int]$bytes[13] -shl 8)
  $h = [int]$bytes[14] -bor ([int]$bytes[15] -shl 8)
  if ($bytes[2] -ne 2 -or $bytes[16] -ne 32) { throw "unsupported TGA type/bpp: type=$($bytes[2]) bpp=$($bytes[16])" }
  $off = 18 + [int]$bytes[0]
  $top = [bool]([int]$bytes[17] -band 0x20)
  $R = New-Object 'int[]' ($w*$h); $G = New-Object 'int[]' ($w*$h)
  $B = New-Object 'int[]' ($w*$h); $A = New-Object 'int[]' ($w*$h)
  for ($y=0; $y -lt $h; $y++) {
    $row = if ($top) { $y } else { $h-1-$y }
    $ro = $off + $row*$w*4
    for ($x=0; $x -lt $w; $x++) {
      $o = $ro + $x*4; $i = $y*$w + $x
      $B[$i] = [int]$bytes[$o]; $G[$i] = [int]$bytes[$o+1]
      $R[$i] = [int]$bytes[$o+2]; $A[$i] = [int]$bytes[$o+3]
    }
  }
  @{ W=$w; H=$h; R=$R; G=$G; B=$B; A=$A; Bytes=$bytes; Off=$off; Top=$top; Desc=[int]$bytes[17] }
}
function Save-Tga([string]$p, $im) {
  $bytes = [byte[]]$im.Bytes.Clone()      # start from the original: every byte outside the
  $w = $im.W; $h = $im.H; $off = $im.Off  # edit is guaranteed byte-identical
  $top = $im.Top
  for ($y=0; $y -lt $h; $y++) {
    $row = if ($top) { $y } else { $h-1-$y }
    $ro = $off + $row*$w*4
    for ($x=0; $x -lt $w; $x++) {
      $o = $ro + $x*4; $i = $y*$w + $x
      $bytes[$o]   = [byte]$im.B[$i]
      $bytes[$o+1] = [byte]$im.G[$i]
      $bytes[$o+2] = [byte]$im.R[$i]
      $bytes[$o+3] = [byte]$im.A[$i]
    }
  }
  $dir = Split-Path $p -Parent
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
  [IO.File]::WriteAllBytes($p, $bytes)
}

function Is-Gold([int]$r,[int]$g,[int]$b) {
  if ($r -lt 110) { return $false }
  if (($r-$b) -lt 45) { return $false }
  if ($g -lt 70) { return $false }
  return (($g-$b) -gt 25)
}
function Lum([int]$r,[int]$g,[int]$b) { return 0.299*$r + 0.587*$g + 0.114*$b }

# ---------------- tryzub silhouette from the artist artwork ----------------
function Load-Tryzub {
  $p = Join-Path $ROOT 'mod\artwork\emblems\tryzub.png'
  $bmp = [System.Drawing.Bitmap]::FromFile($p)
  $iw = $bmp.Width; $ih = $bmp.Height
  $al = New-Object 'byte[]' ($iw*$ih)
  $minx = $iw; $maxx = -1; $miny = $ih; $maxy = -1
  for ($y=0; $y -lt $ih; $y++) {
    for ($x=0; $x -lt $iw; $x++) {
      $av = $bmp.GetPixel($x,$y).A
      $al[$y*$iw+$x] = $av
      if ($av -gt 8) {
        if ($x -lt $minx) { $minx = $x }; if ($x -gt $maxx) { $maxx = $x }
        if ($y -lt $miny) { $miny = $y }; if ($y -gt $maxy) { $maxy = $y }
      }
    }
  }
  $bmp.Dispose()
  if ($maxx -lt 0) { throw 'tryzub.png has no opaque pixels' }
  $cw = $maxx-$minx+1; $ch = $maxy-$miny+1
  $crop = New-Object 'byte[]' ($cw*$ch)
  for ($y=0; $y -lt $ch; $y++) {
    for ($x=0; $x -lt $cw; $x++) { $crop[$y*$cw+$x] = $al[($miny+$y)*$iw+($minx+$x)] }
  }
  @{ W=$cw; H=$ch; A=$crop }
}
function Fit-Mask($src, [int]$th, [int]$tw) {
  $out = New-Object 'byte[]' ($tw*$th)
  for ($y=0; $y -lt $th; $y++) {
    $sy0 = [int][Math]::Floor($y * $src.H / [double]$th)
    $sy1 = [int][Math]::Ceiling(($y+1) * $src.H / [double]$th)
    if ($sy1 -le $sy0) { $sy1 = $sy0+1 }
    for ($x=0; $x -lt $tw; $x++) {
      $sx0 = [int][Math]::Floor($x * $src.W / [double]$tw)
      $sx1 = [int][Math]::Ceiling(($x+1) * $src.W / [double]$tw)
      if ($sx1 -le $sx0) { $sx1 = $sx0+1 }
      $sum = 0; $n = 0
      for ($yy=$sy0; $yy -lt $sy1; $yy++) {
        if ($yy -ge $src.H) { break }
        for ($xx=$sx0; $xx -lt $sx1; $xx++) {
          if ($xx -ge $src.W) { break }
          $sum += $src.A[$yy*$src.W+$xx]; $n++
        }
      }
      $out[$y*$tw+$x] = if ($n -gt 0) { [byte][int]($sum/$n) } else { [byte]0 }
    }
  }
  $out
}

# ---------------- main ----------------
$im = Load-Tga $File
$W = $im.W; $H = $im.H
$scale = $W / 256.0                       # 1.0 for ukr_cb_logo, 4.0 for factionpage
Write-Output ("=== {0}  {1}x{2}  desc=0x{3:X2}  scale={4:N3}" -f (Split-Path $File -Leaf),$W,$H,$im.Desc,$scale)

# 1. gold mask + components -> ring, then device
$gold = New-Object 'bool[]' ($W*$H)
for ($i=0; $i -lt $W*$H; $i++) { if (Is-Gold $im.R[$i] $im.G[$i] $im.B[$i]) { $gold[$i] = $true } }
$lab = New-Object 'int[]' ($W*$H); $nc = 0; $comps = New-Object System.Collections.ArrayList
for ($s=0; $s -lt $gold.Length; $s++) {
  if (-not $gold[$s] -or $lab[$s] -ne 0) { continue }
  $nc++
  $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s] = $nc
  $c = 0; $X0=$W; $X1=-1; $Y0=$H; $Y1=-1
  while ($q.Count -gt 0) {
    $i = $q.Dequeue(); $c++
    $yy = [int][Math]::Floor($i/$W); $xx = $i - $yy*$W
    if ($xx -lt $X0) { $X0 = $xx }; if ($xx -gt $X1) { $X1 = $xx }
    if ($yy -lt $Y0) { $Y0 = $yy }; if ($yy -gt $Y1) { $Y1 = $yy }
    if ($xx -gt 0     -and $gold[$i-1]  -and $lab[$i-1]  -eq 0) { $lab[$i-1]  = $nc; $q.Enqueue($i-1) }
    if ($xx -lt $W-1  -and $gold[$i+1]  -and $lab[$i+1]  -eq 0) { $lab[$i+1]  = $nc; $q.Enqueue($i+1) }
    if ($yy -gt 0     -and $gold[$i-$W] -and $lab[$i-$W] -eq 0) { $lab[$i-$W] = $nc; $q.Enqueue($i-$W) }
    if ($yy -lt $H-1  -and $gold[$i+$W] -and $lab[$i+$W] -eq 0) { $lab[$i+$W] = $nc; $q.Enqueue($i+$W) }
  }
  [void]$comps.Add([PSCustomObject]@{Id=$nc;Px=$c;X0=$X0;X1=$X1;Y0=$Y0;Y1=$Y1;RW=($X1-$X0+1);RH=($Y1-$Y0+1)})
}
$ring = $comps | Sort-Object @{Expression={$_.RW*$_.RH}} -Descending | Select-Object -First 1
$cx = ($ring.X0+$ring.X1)/2.0; $cy = ($ring.Y0+$ring.Y1)/2.0
$rx = $ring.RW/2.0; $ry = $ring.RH/2.0
Write-Output ("  ring   centre ({0:N2},{1:N2})  rx {2:N2}  ry {3:N2}" -f $cx,$cy,$rx,$ry)

# -Cell 'L,T,R,B' switches to per-cell mode: the Command Bar BUTTON atlas is a grid of 66x30
# cells and each carries its own plate and ink state. In this mode the cell rectangle IS the
# ring (there is no wreath), the device is the star inside it, and the "plate" is the cell
# background rather than a gold band below a divider.
if ($Cell) {
  $pp = $Cell -split ','
  if ($pp.Count -ne 4) { throw "-Cell wants 'L,T,R,B', got '$Cell'" }
  $cL=[int]$pp[0]; $cT=[int]$pp[1]; $cR=[int]$pp[2]; $cB=[int]$pp[3]
  Write-Output ("  CELL  ({0},{1})..({2},{3})  {4}x{5}" -f $cL,$cT,$cR,$cB,($cR-$cL+1),($cB-$cT+1))
  $cx = ($cL+$cR)/2.0; $cy = ($cT+$cB)/2.0
  $rx = ($cR-$cL+1)/2.0; $ry = ($cB-$cT+1)/2.0
  # DEVICE detection for a button cell.
  # Do NOT reuse the gold-component logic: in a button cell the device may be WHITE (hot and
  # pressed states) or DARK BRASS (idle), and the strongest gold run in the cell is usually the
  # decorative STRIPE along the top edge, not the star. Measured failure of the naive approach:
  #   idle cell   -> picked a 12x17 fragment (98 px) of the dark-brass star
  #   hot cell    -> picked the 61x3 gold STRIPE
  # So: build a device mask from bright-neutral OR gold, drop any component that is a
  # full-width bar (the stripe), inset past the bevel, then take the largest survivor.
  $cW = $cR-$cL+1; $cH = $cB-$cT+1
  $bev0 = [int][Math]::Max(3, [Math]::Round(3*$scale))
  # Adaptive brightness floor. A fixed threshold works for the idle (dark-brass star) and hot
  # (white star) cells but MISSES the disabled cell, whose star is a dim grey close to its
  # plate - a real Soviet star left in place. So derive the floor from the cell's own
  # distribution: plate median + 45% of the way to its brightest pixel. That tracks each
  # state's contrast instead of assuming one.
  $lums = New-Object System.Collections.Generic.List[int]
  for ($y = $cT+$bev0; $y -le $cB-$bev0; $y++) {
    for ($x = $cL+$bev0; $x -le $cR-$bev0; $x++) {
      $i = $y*$W + $x
      $lums.Add([int](Lum $im.R[$i] $im.G[$i] $im.B[$i]))
    }
  }
  $sorted = $lums.ToArray(); [Array]::Sort($sorted)
  $plateMed = $sorted[[int]($sorted.Count/2)]
  $topLum = $sorted[$sorted.Count-1]
  $floorLum = [int]($plateMed + 0.45*($topLum - $plateMed))
  Write-Output ("  cell plate lum {0}  top {1}  device floor {2}" -f $plateMed,$topLum,$floorLum)
  $devMask = New-Object 'bool[]' ($cW*$cH)
  for ($y = $cT+$bev0; $y -le $cB-$bev0; $y++) {
    for ($x = $cL+$bev0; $x -le $cR-$bev0; $x++) {
      $i = $y*$W + $x
      $r0 = $im.R[$i]; $g0 = $im.G[$i]; $b0 = $im.B[$i]
      $lum0 = Lum $r0 $g0 $b0
      $mx = [Math]::Max($r0,[Math]::Max($g0,$b0)); $mn = [Math]::Min($r0,[Math]::Min($g0,$b0))
      $isBright = ($lum0 -ge $floorLum) -and (($mx-$mn) -le 70)
      $isGoldPx = (Is-Gold $r0 $g0 $b0) -and ($lum0 -ge $plateMed + 12)
      if ($isBright -or $isGoldPx) { $devMask[($y-$cT)*$cW + ($x-$cL)] = $true }
    }
  }
  $dc = 0; $best = $null
  $seen2 = New-Object 'bool[]' ($cW*$cH)
  for ($sy = 0; $sy -lt $cH; $sy++) {
    for ($sx = 0; $sx -lt $cW; $sx++) {
      $si = $sy*$cW + $sx
      if (-not $devMask[$si] -or $seen2[$si]) { continue }
      $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($si); $seen2[$si] = $true
      $n = 0; $x0=$cW; $x1=-1; $y0=$cH; $y1=-1
      while ($q.Count -gt 0) {
        $ci = $q.Dequeue(); $n++
        $yy = [int][Math]::Floor($ci/$cW); $xx = $ci - $yy*$cW
        if ($xx -lt $x0){$x0=$xx}; if ($xx -gt $x1){$x1=$xx}
        if ($yy -lt $y0){$y0=$yy}; if ($yy -gt $y1){$y1=$yy}
        $nL=$xx-1; $nR=$xx+1; $nU=$yy-1; $nD=$yy+1
        $nbList = New-Object System.Collections.Generic.List[int]
        if ($nL -ge 0) { $nbList.Add($yy*$cW+$nL) }
        if ($nR -lt $cW) { $nbList.Add($yy*$cW+$nR) }
        if ($nU -ge 0) { $nbList.Add($nU*$cW+$xx) }
        if ($nD -lt $cH) { $nbList.Add($nD*$cW+$xx) }
        foreach ($nb in $nbList) { if ($devMask[$nb] -and -not $seen2[$nb]) { $seen2[$nb]=$true; $q.Enqueue($nb) } }
      }
      $bw = $x1-$x0+1; $bh = $y1-$y0+1
      if ($bw -ge ($cW - 2*$bev0 - 3)) { continue }        # full-width bar = the stripe
      if ($bh -le 2) { continue }                          # a hairline is not a device
      if ($n -gt $dc) { $dc = $n; $best = @{ X0=($cL+$x0); Y0=($cT+$y0); X1=($cL+$x1); Y1=($cT+$y1); Px=$n } }
    }
  }
  if (-not $best) { throw "no device found inside cell $Cell" }
  $dev = [PSCustomObject]@{ Id=-1; Px=$best.Px; X0=$best.X0; Y0=$best.Y0; X1=$best.X1; Y1=$best.Y1
                            RW=($best.X1-$best.X0+1); RH=($best.Y1-$best.Y0+1) }
  Write-Output ("  device px={0} bbox ({1},{2})..({3},{4}) {5}x{6}" -f $dev.Px,$dev.X0,$dev.Y0,$dev.X1,$dev.Y1,$dev.RW,$dev.RH)
  # inner plate region: the cell minus its bevel (the gold stripe rows are excluded later)
  $bev = [int][Math]::Max(3, [Math]::Round(3*$scale))
  $deepL = $cL + $bev; $deepR = $cR - $bev
  $deepT = $cT + $bev; $deepB = $cB - $bev
} else {
  $deepL = 0; $deepR = 0; $deepT = 0; $deepB = 0
$dev = $comps | Where-Object {
  $_.Id -ne $ring.Id -and
  ([Math]::Sqrt([Math]::Pow((($_.X0+$_.X1)/2.0-$cx)/$rx,2) + [Math]::Pow((($_.Y0+$_.Y1)/2.0-$cy)/$ry,2)) -lt 0.80)
} | Sort-Object Px -Descending | Select-Object -First 1
if (-not $dev) { throw 'no interior device found' }
Write-Output ("  device px={0} bbox ({1},{2})..({3},{4}) {5}x{6}" -f $dev.Px,$dev.X0,$dev.Y0,$dev.X1,$dev.Y1,$dev.RW,$dev.RH)
}

# 2. the blue/gold divider: the row nearest the centre with the most DARK pixels inside the ring.
#    This is the flag's divider bar and it is what the glyph must respect.
#    In -Cell mode there is no roundel and no divider: the cell IS the plate, so the "divider"
#    is set to the cell centre and never used (ClampToBlue is meaningless there).
$rhoMax = 0.72
if ($Cell) {
  $sepY = [int]$cy
  Write-Output ("  cell mode: no divider; plate centre y={0}" -f $sepY)
} else {
$bestY = $null; $bestDark = -1
for ($y = [int]($cy - $ry*0.30); $y -le [int]($cy + $ry*0.30); $y++) {
  if ($y -lt 0 -or $y -ge $H) { continue }
  $dark = 0; $tot = 0
  for ($x = [int]($cx - $rx*$rhoMax); $x -le [int]($cx + $rx*$rhoMax); $x++) {
    if ($x -lt 0 -or $x -ge $W) { continue }
    $rho = [Math]::Sqrt([Math]::Pow(($x-$cx)/$rx,2) + [Math]::Pow(($y-$cy)/$ry,2))
    if ($rho -gt $rhoMax) { continue }
    $i = $y*$W + $x; $tot++
    if (Lum $im.R[$i] $im.G[$i] $im.B[$i] -lt 70) { $dark++ }
  }
  if ($tot -gt 0 -and $dark -gt $bestDark) { $bestDark = $dark; $bestY = $y }
}
$sepY = $bestY
Write-Output ("  blue/gold divider at y={0} ({1:N3} of ry below centre)" -f $sepY, (($sepY-$cy)/$ry))
}

# 3. plate colour = the field the glyph will sit on.
#    Roundel mode: median of the gold band just below the divider.
#    Cell mode: median of the cell background that is neither the device nor the gold stripe.
$listR = New-Object System.Collections.ArrayList
$listG = New-Object System.Collections.ArrayList
$listB = New-Object System.Collections.ArrayList
if ($Cell) {
  for ($y = $deepT; $y -le $deepB; $y++) {
    if ($y -lt 0 -or $y -ge $H) { continue }
    for ($x = $deepL; $x -le $deepR; $x++) {
      if ($x -lt 0 -or $x -ge $W) { continue }
      $i = $y*$W + $x
      if ($lab[$i] -eq $dev.Id) { continue }
      # the gold stripe along a cell's top edge is decoration, not plate
      if (Is-Gold $im.R[$i] $im.G[$i] $im.B[$i] -and ($y - $deepT) -lt [int](3*$scale + 1)) { continue }
      [void]$listR.Add($im.R[$i]); [void]$listG.Add($im.G[$i]); [void]$listB.Add($im.B[$i])
    }
  }
} else {
  for ($y = [int]($sepY + 0.10*$ry); $y -le [int]($sepY + 0.55*$ry); $y++) {
    if ($y -lt 0 -or $y -ge $H) { continue }
    for ($x = [int]($cx - $rx*0.45); $x -le [int]($cx + $rx*0.45); $x++) {
      if ($x -lt 0 -or $x -ge $W) { continue }
      $i = $y*$W + $x
      if (-not (Is-Gold $im.R[$i] $im.G[$i] $im.B[$i])) { continue }
      [void]$listR.Add($im.R[$i]); [void]$listG.Add($im.G[$i]); [void]$listB.Add($im.B[$i])
    }
  }
}
function Med($l) {
  if ($null -eq $l -or $l.Count -eq 0) { return 0 }
  $a = @($l.ToArray() | Sort-Object)
  return $a[[int]($a.Count/2)]
}
$pR = Med $listR; $pG = Med $listG; $pB = Med $listB
Write-Output ("  plate = #{0:X2}{1:X2}{2:X2} from {3} px" -f $pR,$pG,$pB,$listR.Count)

# 4. device ink (what colour the star was painted)
$listDR = New-Object System.Collections.ArrayList
$listDG = New-Object System.Collections.ArrayList
$listDB = New-Object System.Collections.ArrayList
for ($y = $dev.Y0; $y -le $dev.Y1; $y++) {
  for ($x = $dev.X0; $x -le $dev.X1; $x++) {
    if ($y -lt 0 -or $y -ge $H -or $x -lt 0 -or $x -ge $W) { continue }
    $i = $y*$W + $x
    $inDev = if ($Cell) { ($x -ge $dev.X0 -and $x -le $dev.X1 -and $y -ge $dev.Y0 -and $y -le $dev.Y1 -and $devMask[($y-$cT)*$cW + ($x-$cL)]) } else { ($lab[$i] -eq $dev.Id) }
    if (-not $inDev) { continue }
    [void]$listDR.Add($im.R[$i]); [void]$listDG.Add($im.G[$i]); [void]$listDB.Add($im.B[$i])
  }
}
$dR = Med $listDR; $dG = Med $listDG; $dB = Med $listDB
Write-Output ("  device ink = #{0:X2}{1:X2}{2:X2}" -f $dR,$dG,$dB)

# 5. glyph colour + rim colour, per the requested treatment
switch ($GlyphColor) {
  'dark'  { $gR = 0x22; $gG = 0x26; $gB = 0x2A; $rimR = $pR; $rimG = $pG; $rimB = $pB }
  'white' { $gR = 0xEC; $gG = 0xF0; $gB = 0xF4; $rimR = [int]($pR*0.30); $rimG = [int]($pG*0.30); $rimB = [int]($pB*0.30) }
  # 'cellink': inherit whatever ink the cell's own star was painted in. Used for the four
  # Command Bar General states, where idle/hot/pressed/disabled MUST stay visually distinct -
  # forcing one colour would collapse the hot and pressed states into the idle state.
  default { $gR = $dR; $gG = $dG; $gB = $dB; $rimR = [int]($pR*0.32); $rimG = [int]($pG*0.32); $rimB = [int]($pB*0.32) }
}
Write-Output ("  glyph #{0:X2}{1:X2}{2:X2}   rim #{3:X2}{4:X2}{5:X2}" -f $gR,$gG,$gB,$rimR,$rimG,$rimB)

# 6. rebuild the star hole: device bbox grown to swallow its dark outline
$grow = [int][Math]::Round(3.0 * $scale)
$hx0 = [Math]::Max(0, $dev.X0 - $grow); $hx1 = [Math]::Min($W-1, $dev.X1 + $grow)
$hy0 = [Math]::Max(0, $dev.Y0 - $grow); $hy1 = [Math]::Min($H-1, $dev.Y1 + $grow)
$hole = New-Object 'bool[]' ($W*$H)
# The hole must swallow the device AND its entire anti-aliased dark outline, or the outline's
# mid-tones survive the fill and show up as dark specks scattered across the rebuilt field
# (observed in the first dark-tryzub render). So the "dark" threshold is deliberately generous
# (145, not the ~95 a "black" test would use) and the growth radius is local to the device.
$darkNear = New-Object 'bool[]' ($W*$H)
for ($y = $hy0; $y -le $hy1; $y++) {
  for ($x = $hx0; $x -le $hx1; $x++) {
    $i = $y*$W + $x
    $isDevPx = if ($Cell) { ($devMask[($y-$cT)*$cW + ($x-$cL)]) } else { ($lab[$i] -eq $dev.Id) }
    if ($isDevPx) { $hole[$i] = $true }
    elseif (Lum $im.R[$i] $im.G[$i] $im.B[$i] -lt 145) { $darkNear[$i] = $true }
  }
}
$tmp = [bool[]]$hole.Clone()
for ($d = 0; $d -lt ($grow + 6); $d++) {
  $nx = [bool[]]$tmp.Clone()
  for ($y = $hy0; $y -le $hy1; $y++) {
    for ($x = $hx0; $x -le $hx1; $x++) {
      $i = $y*$W + $x
      if ($tmp[$i] -or -not $darkNear[$i]) { continue }
      if (($x -gt 0 -and $tmp[$i-1]) -or ($x -lt $W-1 -and $tmp[$i+1]) -or
          ($y -gt 0 -and $tmp[$i-$W]) -or ($y -lt $H-1 -and $tmp[$i+$W])) { $nx[$i] = $true }
    }
  }
  $tmp = $nx
}
$hole = $tmp

# Swallow the outline's DISCONNECTED fragments too. A star's outline breaks into separate
# pieces at the points, so a flood from the device never reaches them and they survive as
# dark specks scattered across the rebuilt field (visible in the first renders). So: label
# every dark component in a widened window and take any that is clearly part of the old
# device - small relative to it and centred well inside the ring.
$winX0 = [Math]::Max(0, $dev.X0 - [int]($dev.RW*0.35))
$winX1 = [Math]::Min($W-1, $dev.X1 + [int]($dev.RW*0.35))
$winY0 = [Math]::Max(0, $dev.Y0 - [int]($dev.RH*0.35))
$winY1 = [Math]::Min($H-1, $dev.Y1 + [int]($dev.RH*0.35))
$dseen = New-Object 'bool[]' ($W*$H)
$frag = 0
for ($sy = $winY0; $sy -le $winY1; $sy++) {
  for ($sx = $winX0; $sx -le $winX1; $sx++) {
    $si = $sy*$W + $sx
    if ($hole[$si] -or $dseen[$si]) { continue }
    if (-not (Lum $im.R[$si] $im.G[$si] $im.B[$si] -lt 150)) { continue }
    $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($si); $dseen[$si] = $true
    $grp = New-Object System.Collections.Generic.List[int]
    $sxs = 0.0; $sys = 0.0
    while ($q.Count -gt 0) {
      $i = $q.Dequeue(); $grp.Add($i)
      $yy = [int][Math]::Floor($i/$W); $xx = $i - $yy*$W
      $sxs += $xx; $sys += $yy
      # neighbours, bounds-checked explicitly. Do NOT build these with @($i-1,$i+1,...):
      # this PS 5.1 build mangles operators inside @() literals (AGENTS.md).
      $ui = $i - $W; $di = $i + $W; $li = $i - 1; $ri = $i + 1
      $nbs = New-Object System.Collections.Generic.List[int]
      if ($xx -gt $winX0 -and $li -ge 0)            { $nbs.Add($li) }
      if ($xx -lt ($winX1 - 1) -and $ri -lt ($W*$H)) { $nbs.Add($ri) }
      if ($yy -gt $winY0 -and $ui -ge 0)            { $nbs.Add($ui) }
      if ($yy -lt ($winY1 - 1) -and $di -lt ($W*$H)) { $nbs.Add($di) }
      foreach ($nb in $nbs) {
        if ($dseen[$nb] -or $hole[$nb]) { continue }
        $nyy = [int][Math]::Floor($nb/$W); $nxx = $nb - $nyy*$W
        if ($nyy -lt $winY0 -or $nyy -gt $winY1 -or $nxx -lt $winX0 -or $nxx -gt $winX1) { continue }
        if (Lum $im.R[$nb] $im.G[$nb] $im.B[$nb] -lt 150) { $dseen[$nb] = $true; $q.Enqueue($nb) }
      }
    }
    $n = $grp.Count
    if ($n -ge ($dev.Px * 0.6)) { continue }             # not the device itself
    $mcx = $sxs/$n; $mcy = $sys/$n
    $rho = [Math]::Sqrt([Math]::Pow(($mcx-$cx)/$rx,2) + [Math]::Pow(($mcy-$cy)/$ry,2))
    if ($rho -gt 0.72) { continue }                      # outside: leave the wreath alone
    foreach ($i in $grp) { $hole[$i] = $true; $frag++ }
  }
}
if ($frag -gt 0) { Write-Output ("  outline fragments absorbed: {0} px" -f $frag) }
# never eat the wreath: in roundel mode gold pixels outside rho 0.80 are protected.
# In -Cell mode there is no wreath, so the outer ring of the CELL must instead be protected
# (the cell border/bevel) - the same rule with the cell edge as the boundary.
$holePx = 0
for ($y = $hy0; $y -le $hy1; $y++) {
  for ($x = $hx0; $x -le $hx1; $x++) {
    $i = $y*$W + $x
    if (-not $hole[$i]) { continue }
    $rho = [Math]::Sqrt([Math]::Pow(($x-$cx)/$rx,2) + [Math]::Pow(($y-$cy)/$ry,2))
    $protect = ($rho -gt 0.80) -and $gold[$i]
    if ($Cell) { $protect = ($x -le ($deepL-1)) -or ($x -ge ($deepR+1)) -or ($y -le ($deepT-1)) -or ($y -ge ($deepB+1)) }
    if ($protect) { $hole[$i] = $false; continue }
    $holePx++
  }
}
Write-Output ("  star hole {0} px" -f $holePx)

# 7. fill the hole by INTERPOLATING between the nearest clean pixel to the left and to the
#    right IN THE SAME ROW. The artwork's fields are flat along a row in intent but carry a
#    slight gradient and dither in practice, so a single modal colour per row reproduces the
#    hue but flattens the gradient - which showed up as a lighter rectangular band across the
#    gold half (measured: the flat-fill render had a visible step at the divider). Blending
#    the two flanking colours reproduces both the hue and the gradient, and where the two
#    flanking colours disagree sharply (a wreath edge) the nearer one wins.
$fillMode = 'interp'
for ($y = $hy0; $y -le $hy1; $y++) {
  $limL = [int][Math]::Max(0, $cx - $rx*0.97)
  $limR = [int][Math]::Min($W-1, $cx + $rx*0.97)
  $first = -1; $last = -1
  for ($x = $limL; $x -le $limR; $x++) {
    if (-not $hole[$y*$W+$x]) { if ($first -lt 0) { $first = $x }; $last = $x }
  }
  if ($first -lt 0) { continue }
  for ($x = $limL; $x -le $limR; $x++) {
    $i = $y*$W + $x
    if (-not $hole[$i]) { continue }
    # nearest clean left / right
    $lx = -1; $rx2 = -1
    for ($k = $x-1; $k -ge $limL; $k--) { if (-not $hole[$y*$W+$k]) { $lx = $k; break } }
    for ($k = $x+1; $k -le $limR; $k++) { if (-not $hole[$y*$W+$k]) { $rx2 = $k; break } }
    if ($lx -lt 0 -and $rx2 -lt 0) { continue }
    $il = if ($lx -ge 0) { $y*$W+$lx } else { -1 }
    $ir = if ($rx2 -ge 0) { $y*$W+$rx2 } else { -1 }
    if ($il -ge 0 -and $ir -ge 0) {
      $dl = $x - $lx; $dr = $rx2 - $x
      $t = $dl / [double]($dl + $dr)
      $im.R[$i] = [int][Math]::Round($im.R[$il]*(1-$t) + $im.R[$ir]*$t)
      $im.G[$i] = [int][Math]::Round($im.G[$il]*(1-$t) + $im.G[$ir]*$t)
      $im.B[$i] = [int][Math]::Round($im.B[$il]*(1-$t) + $im.B[$ir]*$t)
    } elseif ($il -ge 0) {
      $im.R[$i] = $im.R[$il]; $im.G[$i] = $im.G[$il]; $im.B[$i] = $im.B[$il]
    } else {
      $im.R[$i] = $im.R[$ir]; $im.G[$i] = $im.G[$ir]; $im.B[$i] = $im.B[$ir]
    }
  }
}
Write-Output '  hole rebuilt by row interpolation (gradient preserving)'
# any hole pixel still unreached (outside the sampled row width): copy from the mirrored column
for ($y = $hy0; $y -le $hy1; $y++) {
  for ($x = $hx0; $x -le $hx1; $x++) {
    $i = $y*$W + $x
    if (-not $hole[$i]) { continue }
    $mx = [int][Math]::Round(2.0*$cx - $x)
    if ($mx -ge 0 -and $mx -lt $W) {
      $j = $y*$W + $mx
      if (-not $hole[$j]) { $im.R[$i] = $im.R[$j]; $im.G[$i] = $im.G[$j]; $im.B[$i] = $im.B[$j] }
    }
  }
}
Write-Output '  hole rebuilt by flat-row reconstruction'

# 8. optional: rebuild the wreath's bottom-centre ornament as plate, so the glyph's base has
#    a clean field to sit on instead of merging with the ornament.
if ($ClearOrnament) {
  $clear = 0
  for ($y = [int]($cy + 0.45*$ry); $y -le [int]($cy + 0.92*$ry); $y++) {
    if ($y -lt 0 -or $y -ge $H) { continue }
    for ($x = [int]($cx - 0.30*$rx); $x -le [int]($cx + 0.30*$rx); $x++) {
      if ($x -lt 0 -or $x -ge $W) { continue }
      $i = $y*$W + $x
      if (-not (Is-Gold $im.R[$i] $im.G[$i] $im.B[$i])) { continue }
      $rho = [Math]::Sqrt([Math]::Pow(($x-$cx)/$rx,2) + [Math]::Pow(($y-$cy)/$ry,2))
      if ($rho -gt 0.86) { continue }        # keep the outer ring itself
      $im.R[$i] = $pR; $im.G[$i] = $pG; $im.B[$i] = $pB; $clear++
    }
  }
  Write-Output ("  bottom ornament cleared: {0} px" -f $clear)
}

# 9. glyph geometry.
# The glyph must fill the old device's footprint (the star was ~51x38 for a 0.526 x 0.487 of
# ring radii device) but must NOT be stretched to it: the tryzub's own aspect is 1:1 in the
# source art, and a 21x40 sliver reads as a rocket, not a trident. So height is driven by the
# device HEIGHT and the width follows the source aspect; width is capped only if it would
# run into the wreath.
$tz = Load-Tryzub
$availH = if ($ClampToBlue) { [int](($sepY - 1) - ($dev.Y0 - 1)) } else { $dev.RH + [int][Math]::Round(8*$scale) }
$glyphH = [int][Math]::Round($availH * $GlyphScale)
if ($glyphH -lt 12) { $glyphH = 12 }
$glyphW = [int][Math]::Round($glyphH * ($tz.W / [double]$tz.H))
# clear the wreath: the glyph's half-diagonal must stay inside rho 0.86 so the stroke never
# touches the frame. Without this the trident's arms collide with the meander at 1.32+.
$wreathRho = if ($WreathRho -gt 0) { $WreathRho } else { 0.86 }
if ($Cell) { $wreathRho = 1.60 }   # no wreath in a button cell: the guard would only shrink the glyph
for ($guard = 0; $guard -lt 40; $guard++) {
  $hw = ($glyphW/2.0)/$rx; $hh = ($glyphH/2.0)/$ry
  $diag = [Math]::Sqrt($hw*$hw + $hh*$hh)
  if ($diag -le $wreathRho) { break }
  $glyphH = [int]($glyphH * 0.94); $glyphW = [int]($glyphW * 0.94)
  if ($glyphH -lt 12) { $glyphH = 12; $glyphW = [int][Math]::Round($glyphH*($tz.W/[double]$tz.H)); break }
}
$mask = Fit-Mask $tz $glyphH $glyphW
$gcx = [int][Math]::Round(($dev.X0+$dev.X1)/2.0)
$gcy = if ($ClampToBlue) { [int]($sepY - 1) - [int]($glyphH/2) } else { [int][Math]::Round(($dev.Y0+$dev.Y1)/2.0) }
$gx0 = $gcx - [int]($glyphW/2)
$gy0 = $gcy - [int]($glyphH/2)
Write-Output ("  glyph {0}x{1} at ({2},{3})  clampToBlue={4}" -f $glyphW,$glyphH,$gx0,$gy0,[bool]$ClampToBlue)

# 10. rim = glyph silhouette dilated by RimPx, painted in rim colour, blended
$solid = New-Object 'bool[]' ($glyphW*$glyphH)
for ($y=0; $y -lt $glyphH; $y++) {
  for ($x=0; $x -lt $glyphW; $x++) {
    if ([int]$mask[$y*$glyphW+$x] -gt 96) { $solid[$y*$glyphW+$x] = $true }
  }
}
# BOLDING. The artist tryzub's arms are drawn for a 232px emblem, not a 32px Command Bar
# device. At native size the swap measures LIGHTER than the star it replaces: the star is a
# solid mass, the tryzub is four thin strokes with counters, so at 120x96 it loses the
# Command Bar's optical weight. Dilating the mask is the correct fix at this size rather than
# scaling up, because scaling up would collide with the wreath (see the WreathRho guard).
if ($Bold -gt 0) {
  for ($d = 0; $d -lt $Bold; $d++) {
    $nx = [bool[]]$solid.Clone()
    for ($y=0; $y -lt $glyphH; $y++) {
      for ($x=0; $x -lt $glyphW; $x++) {
        $k = $y*$glyphW+$x
        if ($solid[$k]) { continue }
        if (($x -gt 0 -and $solid[$k-1]) -or ($x -lt $glyphW-1 -and $solid[$k+1]) -or
            ($y -gt 0 -and $solid[$k-$glyphW]) -or ($y -lt $glyphH-1 -and $solid[$k+$glyphW])) { $nx[$k] = $true }
      }
    }
    $solid = $nx
  }
  for ($y=0; $y -lt $glyphH; $y++) {
    for ($x=0; $x -lt $glyphW; $x++) {
      if ($solid[$y*$glyphW+$x] -and $mask[$y*$glyphW+$x] -lt 255) { $mask[$y*$glyphW+$x] = 255 }
    }
  }
}
$rimPx = [int][Math]::Round($RimPx * $scale)
$rimN = 0
if ($rimPx -gt 0) {
  $dil = [bool[]]$solid.Clone()
  for ($d = 0; $d -lt $rimPx; $d++) {
    $nx = [bool[]]$dil.Clone()
    for ($y=0; $y -lt $glyphH; $y++) {
      for ($x=0; $x -lt $glyphW; $x++) {
        $k = $y*$glyphW+$x
        if ($dil[$k]) { continue }
        if (($x -gt 0 -and $dil[$k-1]) -or ($x -lt $glyphW-1 -and $dil[$k+1]) -or
            ($y -gt 0 -and $dil[$k-$glyphW]) -or ($y -lt $glyphH-1 -and $dil[$k+$glyphW])) { $nx[$k] = $true }
      }
    }
    $dil = $nx
  }
  for ($y=0; $y -lt $glyphH; $y++) {
    for ($x=0; $x -lt $glyphW; $x++) {
      $k = $y*$glyphW+$x
      if (-not $dil[$k] -or $solid[$k]) { continue }
      $px = $gx0+$x; $py = $gy0+$y
      if ($px -lt 0 -or $px -ge $W -or $py -lt 0 -or $py -ge $H) { continue }
      $i = $py*$W + $px
      if (-not $Cell -and $gold[$i] -and ([Math]::Sqrt([Math]::Pow(($px-$cx)/$rx,2)+[Math]::Pow(($py-$cy)/$ry,2)) -gt 0.80)) { continue }
      $im.R[$i] = [int][Math]::Round($im.R[$i]*0.35 + $rimR*0.65)
      $im.G[$i] = [int][Math]::Round($im.G[$i]*0.35 + $rimG*0.65)
      $im.B[$i] = [int][Math]::Round($im.B[$i]*0.35 + $rimB*0.65)
      $rimN++
    }
  }
}
Write-Output ("  rim drawn {0} px (weight {1})" -f $rimN,$rimPx)

# 11. paint the glyph
$painted = 0
for ($y=0; $y -lt $glyphH; $y++) {
  for ($x=0; $x -lt $glyphW; $x++) {
    $a = [int]$mask[$y*$glyphW+$x]
    if ($a -le 0) { continue }
    $px = $gx0+$x; $py = $gy0+$y
    if ($px -lt 0 -or $px -ge $W -or $py -lt 0 -or $py -ge $H) { continue }
    $i = $py*$W + $px
    if (-not $Cell -and $gold[$i] -and ([Math]::Sqrt([Math]::Pow(($px-$cx)/$rx,2)+[Math]::Pow(($py-$cy)/$ry,2)) -gt 0.80)) { continue }
    $f = $a/255.0
    $im.R[$i] = [int][Math]::Round($gR*$f + $im.R[$i]*(1-$f))
    $im.G[$i] = [int][Math]::Round($gG*$f + $im.G[$i]*(1-$f))
    $im.B[$i] = [int][Math]::Round($gB*$f + $im.B[$i]*(1-$f))
    if ($a -gt 128) { $painted++ }
  }
}
Write-Output ("  glyph painted {0} solid px" -f $painted)

if ($DryRun) { Write-Output '  DRY RUN'; return }
$out = if ($OutDir) { Join-Path $OutDir (Split-Path $File -Leaf) } else { $File }
Save-Tga $out $im
Write-Output ("  WROTE {0}  {1} bytes" -f $out,(Get-Item $out).Length)






