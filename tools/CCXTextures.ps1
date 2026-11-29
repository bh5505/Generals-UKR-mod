# CCXTextures.ps1 - Track A: author the Ukrainian-identity texture set for the UKRCCX Command Center.
#
# Every output is a NEW name (ukr_ccx_*) so the shipped UKRCMDHQ set stays untouched and the swap is
# reversible. All textures are 32-bit uncompressed TGA, bottom-up, descriptor 0x08 (project convention).
#
# What each one does structurally (see mod\work\UKRAINIAN-STRUCTURE.md):
#   ukr_ccx_dome.tga        -> Carpathian chapel cupola: shingled wood, warm brown-grey, gold cross band.
#                              Paints the GLA dome (UV-mapped cylindrically, v = height).
#   ukr_ccx_dome_d.tga      -> same, burnt (damaged state).
#   ukr_ccx_housetrim.tga   -> khata: whitewash wall (#EDE8DC) with blue (#0057B7) painted trim band.
#                              Paints the HOUSECOLOR* (player-colour) meshes.
#   ukr_ccx_vyshyvanka.tga  -> cross-stitch frieze band: diamonds + eight-pointed stars, red/blue/yellow
#                              on white. Paints the low perimeter wall -> reads as an embroidered band.
#   ukr_ccx_well.tga        -> krynytsia (village well) weathered timber: posts + iron hoops.
#   ukr_ccx_tryzub.tga      -> trident relief plate on weathered stone (door surround).
#   ukr_ccx_woodwall.tga    -> Carpathian horizontal board sheathing (upper set-back storey).
#   ukr_ccx_sandbag.tga     -> sandbag / HESCO tone (flanking stacks).
#   ukr_ccx_conc.tga        -> lime-washed render with blue plinth band (outer walls).
param(
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\artwork\cc-ukrainian'
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
Add-Type -AssemblyName System.Drawing
# GraphicsPath / SmoothingMode live in System.Drawing.dll (namespace System.Drawing.Drawing2D);
# there is no separate "System.Drawing.Drawing2D" assembly to Add-Type.
New-Item -ItemType Directory -Force $OutDir | Out-Null
New-Item -ItemType Directory -Force $PreviewDir | Out-Null

$BLUE = @(0x00, 0x57, 0xB7)
$YELLOW = @(0xFF, 0xD7, 0x00)
$WHITEWASH = @(0xED, 0xE8, 0xDC)
$RED = @(0xC4, 0x1E, 0x3A)

function Pack([int[]]$rgb, [int]$a = 255) {
  return ($a -shl 24) -bor ($rgb[0] -shl 16) -bor ($rgb[1] -shl 8) -bor $rgb[2]
}
# Deterministic hash, purely int32/int64 so PS 5.1 cannot silently widen it to UInt64.
function Hash01([int]$x, [int]$y, [int]$seed) {
  $h1 = [int](((($x * 374761393) + ($y * 668265263) + ($seed * 1442695041)) -band 0x3FFFFFFF))
  $h2 = [int](((($h1 * 1103515245) + 12345) -band 0x3FFFFFFF))
  $h3 = [int](((($h2 * 1103515245) + 12345) -band 0x3FFFFFFF))
  $h4 = [int](($h1 -bxor ($h3 -shr 7)) -band 0x3FFFFFFF)
  return [double]$h4 / 1073741823.0
}
function Mix([int[]]$a, [int[]]$b, [double]$t) {
  if ($t -lt 0) { $t = 0 }; if ($t -gt 1) { $t = 1 }
  return @([int]($a[0] + ($b[0] - $a[0]) * $t), [int]($a[1] + ($b[1] - $a[1]) * $t), [int]($a[2] + ($b[2] - $a[2]) * $t))
}
function Shade([int[]]$c, [double]$f) {
  $r = [int]($c[0] * $f); $g = [int]($c[1] * $f); $b = [int]($c[2] * $f)
  if ($r -gt 255) { $r = 255 }; if ($g -gt 255) { $g = 255 }; if ($b -gt 255) { $b = 255 }
  if ($r -lt 0) { $r = 0 }; if ($g -lt 0) { $g = 0 }; if ($b -lt 0) { $b = 0 }
  return @($r, $g, $b)
}
function Clamp255([int]$v) { if ($v -gt 255) { return 255 }; if ($v -lt 0) { return 0 }; return $v }

# =============================================================== 1) DOME / KAPLYTSIA CUPOLA
# MEASURED UV TOPOLOGY (tools\CCXUvHeight.ps1 -TexId 7, and CCXUvFaces.ps1 face list):
#   the dome is a RADIAL DISC unwrap centred at uv ~(0.50,0.47), NOT a cylindrical one.
#   Faces 372..395 (the 24 big dome faces, z 35.1..50.7) use uv 0.06..0.92 in BOTH axes, with the
#   highest-Z vertices nearest the uv centre -- so radius from the sheet centre == height up the dome.
#   Faces 360..371 are the small cupola drum (uv 0.188..0.320 x 0..0.031) and 354..359 the finial
#   (uv 0..0.188 x 0..0.031) -- both sample the same sheet near a corner, so they just pick up shingles.
# Consequence: paint a single CENTRED radial motif - gold cross boss at the centre (lands on the apex),
# concentric shingle courses outward, dark verge board at the rim. The motif is 4-fold symmetric about
# the centre, so it is also invariant under a u or v flip (orientation-error proof).
function MakeDome([int]$w, [int]$h, [bool]$burnt) {
  $px = New-Object 'int[]' ($w * $h)
  # MEASURED: the apex (z 67.5) is at uv (0.000, 0.016) and radius grows away from it (verified with
  # CCXUvFaces + CCXProject: z 59..67.5 maps to mean v 0.02). So the disc centre is the SHEET CORNER, not
  # the sheet centre. Because uv wraps, all four corners are the same point, so a radial motif centred on
  # the corner covers the whole sheet and is symmetric under any u/v flip.
  $cx = 0.0
  $cy = 0.016 * ($h - 1)
  $maxR = [Math]::Sqrt($w * $w + $h * $h) / 2.0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      # wrap-aware distance to the nearest of the four corners
      # (never build @() with a bare operator expression on this PS build - it corrupts to op_* errors)
      $x0v = $x - $w; $x1v = $x + $w
      $dxs = @($x, $x0v, $x1v)
      $y0v = $y - $cy; $y1v = $y0v + $h; $y2v = $y0v - $h
      $dys = @($y0v, $y1v, $y2v)
      $best = 1e9
      foreach ($ddx in $dxs) { foreach ($ddy in $dys) { $d2 = $ddx * $ddx + $ddy * $ddy; if ($d2 -lt $best) { $best = $d2 } } }
      $r = [Math]::Sqrt($best) / $maxR
      $dx = $x - $cx; $dy = $y - $cy
      $ang = [Math]::Atan2($dy, $dx)
      $n = (Hash01 $x $y 11) - 0.5
      if ($r -lt 0.22) {
        # --- gilt crown at the apex: bright boss + a dark Latin cross on gold
        $au = [Math]::Abs($dx) / ($maxR * 0.22)
        $av = [Math]::Abs($dy) / ($maxR * 0.22)
        $isCross = (($au -lt 0.22) -or ($av -lt 0.16))
        $c = $null
        if ($r -lt 0.075) { $c = Shade @(0xF4, 0xDC, 0x74) (0.95 + 0.12 * $n) }
        elseif ($isCross) { $c = Shade @(0x7E, 0x63, 0x18) (0.92 + 0.14 * $n) }
        else { $c = Shade @(0xCB, 0xA4, 0x2A) (0.90 + 0.16 * $n) }
        # thin gilt ring marking the base of the crown
        if ($r -gt 0.205 -and $r -lt 0.22) { $c = Shade @(0xF0, 0xD5, 0x62) 1.0 }
        if ($burnt) { $c = @((Clamp255 ([int]($c[0] * 0.45) + 12)), (Clamp255 ([int]($c[1] * 0.38) + 9)), (Clamp255 ([int]($c[2] * 0.34) + 8))) }
        $px[$y * $w + $x] = Pack $c
      }
      elseif ($r -lt 0.90) {
        # --- shingles: concentric rings of scalloped courses, shingle count growing outward
        $ringH = 0.105
        $ri = [int][Math]::Floor(($r - 0.22) / $ringH)
        $local = (($r - 0.22) / $ringH) - $ri
        $count = 10 + [int]($ri * 8)
        $af = ($ang / (2 * [Math]::PI)) + 0.5
        $off = 0.0
        if (($ri % 2) -eq 1) { $off = 0.5 / $count }
        $sf = ($af + $off) * $count
        $si = [int][Math]::Floor($sf)
        $sL = $sf - $si
        $q2 = (2.0 * $sL) - 1.0
        $arcR = 1.0 - 0.22 * (1.0 - $q2 * $q2)
        $gap = ($local -gt $arcR)
        $base = @(0x6E, 0x5B, 0x46)
        $alt = @(0x7A, 0x67, 0x4F)
        $c = $base
        if (($si % 3) -eq 0) { $c = $alt }
        $c = Shade $c (0.90 + 0.15 * (Hash01 ($si + 7) $ri 29))
        if ($local -lt 0.16) { $c = Shade $c 0.72 }
        if ($gap) { $c = Shade $c 0.44 }
        if ((-not $gap) -and $local -gt ($arcR - 0.10)) { $c = Shade $c 1.22 }
        $c = Shade $c (0.95 + 0.10 * $n)
        if ($burnt) { $c = @((Clamp255 ([int]($c[0] * 0.42) + 12)), (Clamp255 ([int]($c[1] * 0.36) + 9)), (Clamp255 ([int]($c[2] * 0.34) + 8))) }
        $px[$y * $w + $x] = Pack $c
      }
      else {
        # --- verge board / eave fascia at the rim: dark timber with plank divisions
        $pl = (($ang / (2 * [Math]::PI)) * 40.0)
        $plf = $pl - [Math]::Floor($pl)
        $c = Shade @(0x4E, 0x3F, 0x31) (0.90 + 0.18 * (Hash01 ([int]$pl) 3 41))
        if ($plf -lt 0.15) { $c = Shade $c 0.58 }
        if ($r -gt 0.985) { $c = Shade $c 0.72 }
        $c = Shade $c (0.95 + 0.10 * $n)
        if ($burnt) { $c = @((Clamp255 ([int]($c[0] * 0.42) + 10)), (Clamp255 ([int]($c[1] * 0.36) + 8)), (Clamp255 ([int]($c[2] * 0.34) + 7))) }
        $px[$y * $w + $x] = Pack $c
      }
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 2) KHATA TRIM (HOUSECOLOR meshes)
# CRITICAL ENGINE FACT (W3DAssetManager.cpp L855-861, L1076-1082): any mesh whose name (after the container
# dot) starts with "HOUSECOLOR" has its vertex material ambient+diffuse REPLACED by the player colour
# (Recolor_Vertex_Material). Our faction's PreferredColor is R255 G215 B0 (yellow).
#   final = texture x vertexColour
# So a blue trim painted here would render (0,87,183) x (255,215,0)/255 = (0,73,0) i.e. dark green --
# worse than useless. The correct authoring is a NEAR-WHITE, low-saturation texture: the player colour then
# supplies the gold banding itself, which is exactly the flag's yellow and reads instantly Ukrainian.
# Structure is carried by value (light parapet cap over a slightly darker course), not by hue.
function MakeKhataTrim([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $v = 1.0 - [double]$y / ($h - 1)
      $n = (Hash01 $x $y 5) - 0.5
      $c = Shade $WHITEWASH (0.975 + 0.05 * $n)
      # lime-plaster mottle
      if ((Hash01 ([int]($x / 9)) ([int]($y / 11)) 3) -lt 0.12) { $c = Shade $c 0.94 }
      # parapet cap: a lighter course along the middle of the sampled patch (flip-invariant by symmetry),
      # with a soft shadow line under it - reads as a moulded cornice once tinted
      $d1 = [Math]::Abs($v - 0.50)
      if ($d1 -lt 0.030) { $c = Shade $c 1.03 }
      elseif ($d1 -lt 0.038) { $c = Shade $c 0.86 }
      $d2 = [Math]::Abs($v - 0.66)
      if ($d2 -lt 0.012) { $c = Shade $c 0.90 }
      $px[$y * $w + $x] = Pack $c
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 3) VYSHYVANKA FRIEZE
# A band, not a full wall: whitewash/linen ground with geometric cross-stitch. The frieze is centred in
# the sheet and built to be symmetric top-to-bottom about its centreline, so it stays a frieze (and its
# guard rules stay outside the motif) whichever way v runs on the receiving mesh.
function MakeVyshyvanka([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  $bandTop = 0.62; $bandBot = 0.18
  for ($y = 0; $y -lt $h; $y++) {
    $v = 1.0 - [double]$y / ($h - 1)
    for ($x = 0; $x -lt $w; $x++) {
      $n = (Hash01 $x $y 13) - 0.5
      $c = Shade $WHITEWASH (0.955 + 0.08 * $n)
      if ((Hash01 ([int]($x / 7)) ([int]($y / 9)) 19) -lt 0.10) { $c = Shade $c 0.905 }
      $px[$y * $w + $x] = Pack $c
    }
  }
  # band ground: unbleached linen with a weave
  $linen = @(0xE4, 0xDC, 0xC6)
  $rowTopY = [int](($h - 1) - $bandTop * ($h - 1))
  $rowBotY = [int](($h - 1) - $bandBot * ($h - 1))
  for ($y = $rowTopY; $y -le $rowBotY; $y++) {
    $n2 = (Hash01 ($y * 7) $y 23) - 0.5
    for ($x = 0; $x -lt $w; $x++) {
      $weave = 0.962
      if ((($x + $y) % 2) -eq 0) { $weave = 1.0 }
      $px[$y * $w + $x] = Pack (Shade $linen ($weave * (0.972 + 0.05 * $n2)))
    }
  }
  # --- geometric cross-stitch on a coarse lattice; motif is symmetric about the band centre row
  $cell = 2
  $motifCount = 8
  $motifW = [int]($w / $motifCount)
  $rows = [int](($rowBotY - $rowTopY) / $cell)
  $midRow = [int](($rows - 1) / 2)
  $ringOuter = [int]($midRow * 0.84)
  $ringInner = [int]($midRow * 0.36)
  for ($m = 0; $m -lt $motifCount; $m++) {
    $cols = [int]($motifW / $cell) - 2
    $cxs = [int](($cols - 1) / 2)
    $baseX = [int]($m * $motifW / $cell) + 1
    $ir = [int]($ringOuter * 0.62)
    for ($r = 0; $r -lt $rows; $r++) {
      for ($cc = 0; $cc -lt $cols; $cc++) {
        $dr = $r - $midRow
        $dc = $cc - $cxs
        $adr = [Math]::Abs($dr); $adc = [Math]::Abs($dc)
        $on = $false
        $col = $RED
        if (($adr + $adc) -eq $ringOuter) { $on = $true; $col = $RED }         # outer diamond
        if (($adr + $adc) -eq $ringInner) { $on = $true; $col = $BLUE }        # inner diamond
        if (($dc -eq 0 -and $adr -le $ringOuter) -or ($dr -eq 0 -and $adc -le $ringOuter)) { $on = $true; $col = $BLUE }   # 8-point cardinal rays
        if (($adr -eq $adc) -and ($adr -le $ir)) { $on = $true; $col = $RED }   # diagonal rays
        if ($dr -eq 0 -and $dc -eq 0) { $on = $true; $col = $YELLOW }            # centre
        if (($adr -eq $midRow) -and ($adc -eq $cxs)) { $on = $true; $col = $YELLOW }  # corner ticks
        if (-not $on) { continue }
        $x0 = ($baseX + $cc) * $cell
        $y0 = $rowTopY + $r * $cell
        for ($dy = 0; $dy -lt $cell; $dy++) {
          for ($dx = 0; $dx -lt $cell; $dx++) {
            $pxx = $x0 + $dx; $pyy = $y0 + $dy
            if ($pxx -lt 0 -or $pxx -ge $w -or $pyy -lt 0 -or $pyy -ge $h) { continue }
            $px[$pyy * $w + $pxx] = Pack $col
          }
        }
      }
    }
  }
  # --- guard rules just inside each edge of the band (symmetric, so flip-invariant)
  # NOTE: never put a bare '+' inside an @() element on this PS build (silent op_Addition errors) - precompute.
  $yA = $rowTopY + $cell
  $yB = $rowTopY + 2 * $cell
  $yC = $rowBotY - 2 * $cell
  $yD = $rowBotY - $cell
  $ys = @($yA, $yB, $yC, $yD)
  foreach ($yy in $ys) {
    if ($yy -lt 0 -or $yy -ge $h) { continue }
    for ($x = 0; $x -lt $w; $x++) { $px[$yy * $w + $x] = Pack $BLUE }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 4) KRYNYTSIA (village well) TIMBER
function MakeWellTimber([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $u = [double]$x / $w
      $v = 1.0 - [double]$y / ($h - 1)
      $n = (Hash01 $x $y 31) - 0.5
      $postW = 1.0 / 6.0
      $pi2 = [int][Math]::Floor($u / $postW)
      $pl = ($u / $postW) - $pi2
      $c = Shade @(0x6A, 0x5E, 0x4E) (0.86 + 0.26 * (Hash01 $pi2 3 37))
      $c = Shade $c (0.93 + 0.13 * (Hash01 ([int]($pl * 7)) ($pi2 * 3) 43))
      if ($pl -lt 0.10 -or $pl -gt 0.90) { $c = Shade $c 0.50 }
      if (($v -gt 0.30 -and $v -lt 0.36) -or ($v -gt 0.68 -and $v -lt 0.74)) {
        $c = Shade @(0x3A, 0x3A, 0x3C) (0.85 + 0.30 * $n)
        if ($v -gt 0.31 -and $v -lt 0.325) { $c = Shade $c 1.35 }
      }
      $c = Shade $c (1.0 - 0.14 * $v)
      $px[$y * $w + $x] = Pack $c
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 5) TRYZUB RELIEF PLATE
function MakeTryzub([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $n = (Hash01 $x $y 53) - 0.5
      $c = Shade @(0xB9, 0xB2, 0xA4) (0.95 + 0.10 * $n)
      if ((Hash01 ([int]($x / 5)) ([int]($y / 6)) 59) -lt 0.09) { $c = Shade $c 0.90 }
      $px[$y * $w + $x] = Pack $c
    }
  }
  # trident in gilt relief: draw at 4x with GDI+, box-downsample, then derive a bevel from the mask
  $ss = 4
  $bw = $w * $ss; $bh = $h * $ss
  $bmp = New-Object System.Drawing.Bitmap($bw, $bh)
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::FromArgb(0, 0, 0, 0))
  $gold = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 0xD8, 0xB0, 0x38))
  $u2 = [double]$bw / 100.0
  $cx = 50.0 * $u2
  $g.FillRectangle($gold, [single]($cx - 3.4 * $u2), [single](24 * $u2), [single](6.8 * $u2), [single](54 * $u2))
  $arrow = New-Object System.Drawing.Drawing2D.GraphicsPath
  $arrow.AddPolygon(@(
      [System.Drawing.PointF]::new([single]($cx - 8.5 * $u2), [single](28 * $u2)),
      [System.Drawing.PointF]::new([single]$cx, [single](3 * $u2)),
      [System.Drawing.PointF]::new([single]($cx + 8.5 * $u2), [single](28 * $u2))))
  $g.FillPath($gold, $arrow)
  $prong = New-Object System.Drawing.Drawing2D.GraphicsPath
  $prong.AddPolygon(@(
      [System.Drawing.PointF]::new([single](30 * $u2), [single](38 * $u2)),
      [System.Drawing.PointF]::new([single](20 * $u2), [single](16 * $u2)),
      [System.Drawing.PointF]::new([single](36 * $u2), [single](30 * $u2)),
      [System.Drawing.PointF]::new([single](34 * $u2), [single](70 * $u2)),
      [System.Drawing.PointF]::new([single](27 * $u2), [single](70 * $u2))))
  $g.FillPath($gold, $prong)
  $g.TranslateTransform([single]$bw, 0)
  $g.ScaleTransform(-1, 1)
  $g.FillPath($gold, $prong)
  $g.ResetTransform()
  $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 0xD8, 0xB0, 0x38), [single](5.4 * $u2))
  $pen.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $pen.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $arc = New-Object System.Drawing.Drawing2D.GraphicsPath
  $arc.AddArc([single](24 * $u2), [single](54 * $u2), [single](52 * $u2), [single](32 * $u2), 18, 144)
  $g.DrawPath($pen, $arc)
  $g.Dispose()
  # mask + colour, then bevel
  $mask = New-Object 'double[]' ($w * $h)
  $cr = New-Object 'int[]' ($w * $h)
  $cg = New-Object 'int[]' ($w * $h)
  $cb = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $sa = 0; $sr = 0; $sg = 0; $sb2 = 0
      for ($sy2 = 0; $sy2 -lt $ss; $sy2++) {
        for ($sx2 = 0; $sx2 -lt $ss; $sx2++) {
          $c = $bmp.GetPixel($x * $ss + $sx2, $y * $ss + $sy2)
          if ($c.A -gt 0) { $sa += $c.A; $sr += $c.R; $sg += $c.G; $sb2 += $c.B }
        }
      }
      $idx = $y * $w + $x
      $mask[$idx] = [double]$sa / ($ss * $ss * 255.0)
      if ($sa -gt 0) {
        $den = [double]$sa / 255.0
        $cr[$idx] = [int]($sr / $den); $cg[$idx] = [int]($sg / $den); $cb[$idx] = [int]($sb2 / $den)
      }
    }
  }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $idx = $y * $w + $x
      if ($mask[$idx] -le 0.02) { continue }
      $base = @($cr[$idx], $cg[$idx], $cb[$idx])
      $f = 1.0
      $ul = 0.0; $br = 0.0
      if ($x -gt 0 -and $y -gt 0) { $ul = $mask[($y - 1) * $w + ($x - 1)] }
      if ($x -lt ($w - 1) -and $y -lt ($h - 1)) { $br = $mask[($y + 1) * $w + ($x + 1)] }
      if ($ul -lt 0.35) { $f = 1.26 }
      if ($br -lt 0.35) { $f = 0.60 }
      $c = Shade $base $f
      # composite over the stone by mask coverage
      $m = $mask[$idx]
      if ($m -gt 0.999) { $px[$idx] = Pack $c }
      else {
        $old = $px[$idx]
        $or2 = ($old -shr 16) -band 0xFF; $og = ($old -shr 8) -band 0xFF; $ob = $old -band 0xFF
        $mr = [int]($c[0] * $m + $or2 * (1 - $m))
        $mg = [int]($c[1] * $m + $og * (1 - $m))
        $mb = [int]($c[2] * $m + $ob * (1 - $m))
        $px[$idx] = Pack @($mr, $mg, $mb)
      }
    }
  }
  $bmp.Dispose()
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 6) CARPATHIAN WOOD SHEATHING
function MakeWoodWall([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $u = [double]$x / $w
      $v = 1.0 - [double]$y / ($h - 1)
      $n = (Hash01 $x $y 61) - 0.5
      $courseH = 1.0 / 8.0
      $ci = [int][Math]::Floor($v / $courseH)
      $local = ($v / $courseH) - $ci
      $c = Shade @(0x74, 0x62, 0x4C) (0.86 + 0.24 * (Hash01 $ci 3 67))
      if ($local -lt 0.07) { $c = Shade $c 0.46 }
      elseif ($local -gt 0.93) { $c = Shade $c 1.18 }
      $c = Shade $c (0.94 + 0.11 * (Hash01 ([int]($u * 40)) $ci 71))
      $c = Shade $c (0.96 + 0.08 * $n)
      $px[$y * $w + $x] = Pack $c
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 7) SANDBAG / HESCO
function MakeSandbag([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $u = [double]$x / $w
      $v = 1.0 - [double]$y / ($h - 1)
      $n = (Hash01 $x $y 73) - 0.5
      $bagH = 1.0 / 6.0
      $bagW = 1.0 / 4.0
      $row = [int][Math]::Floor($v / $bagH)
      $off = 0.0
      if (($row % 2) -eq 1) { $off = $bagW * 0.5 }
      $uc = $u + $off
      $col = [int][Math]::Floor($uc / $bagW)
      $lx = ($uc / $bagW) - $col
      $ly = ($v / $bagH) - $row
      $c = Shade @(0x8E, 0x82, 0x63) (0.90 + 0.20 * (Hash01 $col $row 79))
      $e1 = [Math]::Min($lx, 1 - $lx); $e2 = [Math]::Min($ly, 1 - $ly)
      $edge = [Math]::Min($e1, $e2)
      if ($edge -lt 0.10) { $c = Shade $c 0.58 }
      elseif ($edge -lt 0.20) { $c = Shade $c 0.82 }
      if ($ly -gt 0.88) { $c = Shade $c 1.14 }
      $c = Shade $c (0.95 + 0.12 * $n)
      $px[$y * $w + $x] = Pack $c
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 8) LIME RENDER + BLUE BANDS
# The blue band is put at BOTH edges of the sheet (a plinth at the wall base and a painted cornice at the
# top). Two reasons: (a) both are authentic khata detailing, and (b) it makes the largest surface in the
# building immune to any v-orientation error, which matters because the wall slot's uv has several
# islands and I cannot view a screenshot to confirm the flip.
function MakeConc([int]$w, [int]$h, [bool]$burnt) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $v = 1.0 - [double]$y / ($h - 1)
    for ($x = 0; $x -lt $w; $x++) {
      $n = (Hash01 $x $y 83) - 0.5
      $c = Shade @(0xC6, 0xBE, 0xAE) (0.95 + 0.09 * $n)
      if ((Hash01 ([int]($x / 11)) ([int]($y / 13)) 89) -lt 0.13) { $c = Shade $c 0.91 }
      if ((Hash01 ([int]($x / 3)) 0 97) -lt 0.10) { $c = Shade $c (0.97 - 0.10 * $v) }
      # blue band at BOTH edges (plinth below / cornice above) - orientation-proof
      if ($v -lt 0.085 -or $v -gt 0.915) { $c = Shade $BLUE (0.92 + 0.16 * $n) }
      if (($v -ge 0.085 -and $v -lt 0.095) -or ($v -gt 0.905 -and $v -le 0.915)) { $c = Shade $BLUE 1.35 }
      if ($burnt) { $c = @((Clamp255 ([int]($c[0] * 0.45) + 10)), (Clamp255 ([int]($c[1] * 0.40) + 8)), (Clamp255 ([int]($c[2] * 0.38) + 7))) }
      $px[$y * $w + $x] = Pack $c
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 9) CARPATHIAN PLANK DOOR
# The door slot (measured: u span 2.74, v 0..1, z 0..19.5) samples the sheet ~2.7 times horizontally and
# once vertically, so the motif must be VERTICALLY symmetric and horizontally repeating: a boarded
# timber door under a painted blue lintel, with a small gilt boss at the centre of each vertical repeat.
function MakeDoor([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $u = [double]$x / $w
      $v = 1.0 - [double]$y / ($h - 1)
      $n = (Hash01 $x $y 101) - 0.5
      # 6 vertical boards
      $bw2 = 1.0 / 6.0
      $bi = [int][Math]::Floor($u / $bw2)
      $bl = ($u / $bw2) - $bi
      $c = Shade @(0x6B, 0x55, 0x3C) (0.88 + 0.24 * (Hash01 $bi 5 103))
      $c = Shade $c (0.94 + 0.12 * (Hash01 ([int]($bl * 9)) $bi 107))
      if ($bl -lt 0.08 -or $bl -gt 0.92) { $c = Shade $c 0.44 }        # board joints
      # iron strap hinges: two horizontal bands, symmetric about the door centre
      $d1 = [Math]::Abs($v - 0.30); $d2 = [Math]::Abs($v - 0.70)
      if ($d1 -lt 0.030 -or $d2 -lt 0.030) {
        $c = Shade @(0x38, 0x38, 0x3A) (0.86 + 0.28 * $n)
        if (($d1 -lt 0.008) -or ($d2 -lt 0.008)) { $c = Shade $c 1.40 }   # rivet glint
      }
      # blue painted lintel band at BOTH the top and the bottom edge (flip-invariant)
      if ($v -gt 0.945 -or $v -lt 0.055) { $c = Shade $BLUE (0.92 + 0.14 * $n) }
      # small gilt boss at the door centre
      $bx = ($u - [Math]::Floor($u * 1.0)) - 0.5
      $bd = [Math]::Sqrt($bx * $bx + ($v - 0.5) * ($v - 0.5) * 4.0)
      if ($bd -lt 0.055) { $c = Shade @(0xC9, 0xA2, 0x27) (0.94 + 0.12 * $n) }
      $px[$y * $w + $x] = Pack $c
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== 10) CARPATHIAN BELL TOWER
# For the appended donor tower (CBTalTower). Its uv is a simple vertical strip unwrap: v runs once over
# the shaft height and u holds the four faces side by side (measured with CCXUvFaces: u 0.000..0.179 per
# face, v 0.006..1.003 over z 0.1..66.4). So a horizontal band in the image becomes a horizontal band on
# the tower, and the motif must be symmetric about the vertical axis so it reads on all four sides.
function MakeTower([int]$w, [int]$h) {
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $t = [double]$y / ($h - 1)          # 0 = tower top, 1 = tower base (v=1 is the top per the uv dump)
    for ($x = 0; $x -lt $w; $x++) {
      $u = [double]$x / $w
      $n = (Hash01 $x $y 211) - 0.5
      # ---- vertical zones: belfry opening / shingled spire / shaft
      if ($t -lt 0.16) {
        # bell-stage opening: dark void framed by timber posts
        $edge = [Math]::Min($u, 1.0 - $u)
        $c = @(0x1E, 0x18, 0x12)
        if ($edge -lt 0.10) { $c = Shade @(0x5A, 0x48, 0x36) (0.90 + 0.18 * $n) }
        # a hint of a dark bell silhouette
        $bd = [Math]::Sqrt(($u - 0.5) * ($u - 0.5) * 6.0 + (($t - 0.09) * 12.0) * (($t - 0.09) * 12.0))
        if ($bd -lt 0.30) { $c = Shade @(0x39, 0x2F, 0x22) 1.0 }
        $px[$y * $w + $x] = Pack (Shade $c (0.96 + 0.08 * $n))
      }
      elseif ($t -lt 0.30) {
        # ---- shingled spire courses (narrowed up top is handled by geometry, so keep it flat here)
        $courseH = 0.022
        $ci = [int][Math]::Floor(($t - 0.16) / $courseH)
        $local = (($t - 0.16) / $courseH) - $ci
        $sw = 0.125
        $off = 0.0
        if (($ci % 2) -eq 1) { $off = $sw * 0.5 }
        $sx = ($u + $off) / $sw
        $si = [int][Math]::Floor($sx)
        $sL = $sx - $si
        $q2 = (2.0 * $sL) - 1.0
        $arcY = 1.0 - 0.30 * (1.0 - $q2 * $q2)
        $gap = ($local -gt $arcY)
        $c = @(0x6E, 0x5B, 0x46)
        if (($si % 3) -eq 0) { $c = @(0x7A, 0x67, 0x4F) }
        if ($local -lt 0.14) { $c = Shade $c 0.74 }
        if ($gap) { $c = Shade $c 0.46 }
        if ((-not $gap) -and $local -gt ($arcY - 0.10)) { $c = Shade $c 1.20 }
        $px[$y * $w + $x] = Pack (Shade $c (0.95 + 0.10 * $n))
      }
      else {
        # ---- shaft: whitewashed timber-framed wall with a blue band and a small arched window
        $c = Shade @(0xE2, 0xDD, 0xCF) (0.96 + 0.06 * $n)
        if ((Hash01 ([int]($x / 8)) ([int]($y / 10)) 223) -lt 0.12) { $c = Shade $c 0.93 }
        # dark timber corner posts at both edges (mirror-symmetric, so all four faces match)
        $edge = [Math]::Min($u, 1.0 - $u)
        if ($edge -lt 0.055) { $c = Shade @(0x4A, 0x3B, 0x2C) (0.92 + 0.14 * $n) }
        # blue painted band at the base
        if ($t -gt 0.90 -and $t -lt 0.945) { $c = Shade $BLUE (0.92 + 0.14 * $n) }
        if ($t -gt 0.945 -and $t -lt 0.952) { $c = Shade $BLUE 1.30 }
        # arched window centred on the face
        $wx = ($u - 0.5) * 2.4
        $wy = ($t - 0.58) * 2.4
        if (($wx * $wx + $wy * $wy) -lt 0.055) {
          $c = Shade @(0x2A, 0x32, 0x38) 1.0
          if (($wx * $wx + $wy * $wy) -gt 0.040) { $c = Shade @(0x8C, 0x86, 0x78) 1.0 }   # reveal
        }
        $px[$y * $w + $x] = Pack $c
      }
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# =============================================================== EMIT
$made = New-Object System.Collections.Generic.List[object]
function Emit([string]$name, $img, [string]$desc) {
  $path = Join-Path $OutDir $name
  $n = WriteTga32 $path $img.W $img.H $img.Px
  $script:made.Add([pscustomobject]@{ Name = $name; W = $img.W; H = $img.H; Bytes = $n; Desc = $desc })
  '{0,-26} {1,4}x{2,-4} {3,7} B   {4}' -f $name, $img.W, $img.H, $n, $desc
}

Emit 'ukr_ccx_dome.tga' (MakeDome 128 128 $false) 'kaplytsia cupola: shingled wood + gold cross band (dome)'
Emit 'ukr_ccx_dome_d.tga' (MakeDome 128 128 $true) 'kaplytsia cupola, burnt (damaged)'
Emit 'ukr_ccx_housetrim.tga' (MakeKhataTrim 128 128) 'khata whitewash parapet + cornice (player colour tints it gold)'
Emit 'ukr_ccx_vyshyvanka.tga' (MakeVyshyvanka 128 128) 'vyshyvanka cross-stitch frieze: diamonds + 8-point stars'
Emit 'ukr_ccx_well.tga' (MakeWellTimber 128 128) 'krynytsia timber: weathered posts + iron hoops'
Emit 'ukr_ccx_tryzub.tga' (MakeTryzub 128 128) 'tryzub gilt relief plate on stone'
Emit 'ukr_ccx_woodwall.tga' (MakeWoodWall 128 128) 'Carpathian horizontal board sheathing'
Emit 'ukr_ccx_sandbag.tga' (MakeSandbag 128 128) 'sandbag / HESCO courses'
Emit 'ukr_ccx_conc.tga' (MakeConc 128 128 $false) 'lime render + blue plinth band'
Emit 'ukr_ccx_conc_d.tga' (MakeConc 128 128 $true) 'lime render + blue plinth, burnt'
Emit 'ukr_ccx_door.tga' (MakeDoor 128 128) 'Carpathian plank door + iron straps + blue lintel'
Emit 'ukr_ccx_door_d.tga' (MakeDoor 128 128) 'Carpathian plank door, burnt (damaged)'
Emit 'ukr_ccx_tower.tga' (MakeTower 128 128) 'bell tower: belfry opening / shingle spire / whitewashed shaft'

# =============================================================== PREVIEWS (384px PNG, nearest upscale)
function SavePreview([string]$tgaName, [string]$pngName) {
  $r = ReadTga (Join-Path $OutDir $tgaName)
  $scale = [int][Math]::Ceiling(384.0 / [Math]::Max($r.W, $r.H))
  $ow = $r.W * $scale; $oh = $r.H * $scale
  $bmp = New-Object System.Drawing.Bitmap($ow, $oh)
  for ($y = 0; $y -lt $oh; $y++) {
    for ($x = 0; $x -lt $ow; $x++) {
      $c = $r.Px[([int]($y / $scale)) * $r.W + [int]($x / $scale)]
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, ($c -shr 16) -band 0xFF, ($c -shr 8) -band 0xFF, $c -band 0xFF))
    }
  }
  $bmp.Save((Join-Path $PreviewDir $pngName), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  'preview  {0,-26} -> {1} ({2}x{3})' -f $tgaName, $pngName, $ow, $oh
}
SavePreview 'ukr_ccx_dome.tga' 'ccx_dome_384.png'
SavePreview 'ukr_ccx_dome_d.tga' 'ccx_dome_d_384.png'
SavePreview 'ukr_ccx_housetrim.tga' 'ccx_housetrim_384.png'
SavePreview 'ukr_ccx_vyshyvanka.tga' 'ccx_vyshyvanka_384.png'
SavePreview 'ukr_ccx_well.tga' 'ccx_well_384.png'
SavePreview 'ukr_ccx_tryzub.tga' 'ccx_tryzub_384.png'
SavePreview 'ukr_ccx_woodwall.tga' 'ccx_woodwall_384.png'
SavePreview 'ukr_ccx_sandbag.tga' 'ccx_sandbag_384.png'
SavePreview 'ukr_ccx_conc.tga' 'ccx_conc_384.png'
SavePreview 'ukr_ccx_door.tga' 'ccx_door_384.png'
SavePreview 'ukr_ccx_door_d.tga' 'ccx_door_d_384.png'
SavePreview 'ukr_ccx_tower.tga' 'ccx_tower_384.png'

# =============================================================== manifest
$man = New-Object System.Collections.Generic.List[string]
$man.Add('# UKRCCX Track A texture manifest (authored by tools\CCXTextures.ps1)')
$man.Add(('name' + [char]9 + 'size' + [char]9 + 'bytes' + [char]9 + 'depicts'))
foreach ($m in $made) { $man.Add(($m.Name + [char]9 + ('{0}x{1}' -f $m.W, $m.H) + [char]9 + $m.Bytes + [char]9 + $m.Desc)) }
[System.IO.File]::WriteAllLines((Join-Path $PreviewDir 'ccx-textures-manifest.tsv'), $man, (New-Object System.Text.UTF8Encoding($false)))
''
'manifest -> ccx-textures-manifest.tsv'
"textures: $($made.Count)   previews: 11   -> $PreviewDir"
