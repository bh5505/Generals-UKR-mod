<#
GenBarracks.ps1 - Ukrainian faction barracks texture set (20 PNGs).
8-bit RGBA (color type 6, straight alpha), exact sizes, flat painted style.
PS 5.1 + System.Drawing. Re-runnable: fixed seed => reproducible output.
Outputs to mod\artwork\barracks\ (this folder).
#>
param([int]$Seed = 20261126)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = (Get-Item $PSScriptRoot).Parent.Parent.Parent.FullName
$out  = $PSScriptRoot
$rng  = New-Object System.Random($Seed)

# ---------- palette (Ukrainian official) ----------
$C_BLUE   = @(0, 87, 183)      # flag blue #0057B7
$C_YELLOW = @(255, 215, 0)     # flag yellow #FFD700
$C_STEEL  = @(46, 50, 56)      # steel gray #2E3238
$C_OFFWH  = @(242, 242, 232)   # stencil off-white #F2F2E8
$C_CANVAS = @(216, 216, 206)   # canvas off-white #D8D8CE (R=G, cool cast)
$C_CONC_L = @(200, 204, 208)   # #C8CCD0
$C_CONC_D = @(138, 143, 148)   # #8A8F94
$C_CONC_M = @(169, 174, 178)   # mid concrete
$C_CONC_W = @(154, 160, 166)   # weathered well concrete #9AA0A6
$C_RAW    = @(126, 132, 138)   # raw concrete #7E848A
$C_SEAM_C = @(95, 100, 106)    # concrete seam #5F646A
$C_SEAM_K = @(38, 42, 47)      # dark wall seam #262A2F
$C_SEAM_W = @(118, 124, 130)   # well seam #767C82
$C_SCUFF  = @(74, 78, 84)      # scuff #4A4E54
$C_GOLD_W = @(200, 168, 0)     # worn yellow #C8A800
$C_GOLD_D = @(184, 153, 0)     # edge wear fleck #B89900
$C_SCR    = @(255, 229, 77)    # light scratch #FFE54D
$C_ROOF   = @(106, 111, 117)   # #6A6F75
$C_ROOF_L = @(126, 132, 139)   # rib highlight #7E848B
$C_ROOF_D = @(86, 91, 97)      # rib shadow #565B61
$C_ROOF_S = @(74, 79, 85)      # rib seam #4A4F55
$C_WEAR   = @(130, 136, 143)   # wear spot #82888F
$C_BLUE_S = @(61, 125, 196)    # light scratch on blue #3D7DC4
$C_BLUE_D = @(28, 58, 104)     # dark blue seam #1C3A68
$C_GNIM   = @(11, 60, 114)     # blue + grime blend
$C_DKR    = @(110, 115, 122)   # #6E737A
$C_DKR2   = @(86, 91, 97)      # #565B61
$C_BURN   = @(26, 28, 30)      # #1A1C1E
$C_CHAR   = @(38, 40, 43)      # #26282B
$C_ASH    = @(58, 61, 64)      # #3A3D40
$C_VOID   = @(20, 22, 24)      # #141618
$C_GNIM_K = @(38, 41, 46)      # dark wall grime #26292E
$C_WAT_T  = @(51, 64, 78)      # water top #33404E
$C_WAT_B  = @(42, 54, 68)      # water bottom #2A3644
$C_RIP    = @(70, 88, 106)     # ripple #46586A
$C_WIRE   = @(122, 128, 135)   # #7A8087
$C_WIRE_H = @(154, 160, 167)   # #9AA0A7
$C_RAIL   = @(106, 112, 118)   # #6A7076
$C_RIB_H  = @(88, 92, 98)      # dark rib highlight #585C62
$C_RIB_S  = @(58, 61, 66)      # dark rib shadow #3A3D42
$C_RIB_K  = @(50, 53, 56)      # dark rib seam #323538
$C_STRK   = @(46, 49, 52)      # scorch streak #2E3134

# ---------- core helpers ----------
function Cl([int]$v) { if ($v -lt 0) { return 0 }; if ($v -gt 255) { return 255 }; return $v }

function New-Tex([int]$w, [int]$h) {
  return @{ W = $w; H = $h; Buf = (New-Object byte[] ($w * $h * 4)) }
}

function Set-Pix($t, [int]$x, [int]$y, $rgb, [int]$a) {
  if ($x -lt 0 -or $x -ge $t.W -or $y -lt 0 -or $y -ge $t.H) { return }
  $o = ($y * $t.W + $x) * 4
  $t.Buf[$o] = [byte]$rgb[2]; $t.Buf[$o + 1] = [byte]$rgb[1]
  $t.Buf[$o + 2] = [byte]$rgb[0]; $t.Buf[$o + 3] = [byte]$a
}

function Fill-Rect($t, [int]$x0, [int]$y0, [int]$x1, [int]$y1, $rgb, [int]$a) {
  if ($x0 -lt 0) { $x0 = 0 }; if ($y0 -lt 0) { $y0 = 0 }
  if ($x1 -ge $t.W) { $x1 = $t.W - 1 }; if ($y1 -ge $t.H) { $y1 = $t.H - 1 }
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) { Set-Pix $t $x $y $rgb $a }
  }
}

function Fill-Rows($t, [int]$y0, [int]$y1, $rgb, [int]$a) { Fill-Rect $t 0 $y0 ($t.W - 1) $y1 $rgb $a }

function Add-Grain($t, [int]$amp, [int]$y0, [int]$y1, [switch]$Neutral, [switch]$Luma) {
  # Neutral: shared R+G offset (keeps R=G neutral cast, avoids warm tint)
  # Luma: shared offset on all 3 channels (preserves channel order, no warm pixels)
  $buf = $t.Buf
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = 0; $x -lt $t.W; $x++) {
      $o = ($y * $t.W + $x) * 4
      if ([int]$buf[$o + 3] -ne 255) { continue }
      if ($Luma) {
        $d = $rng.Next(-$amp, $amp + 1)
        $buf[$o]     = [byte](Cl ([int]$buf[$o] + $d))
        $buf[$o + 1] = [byte](Cl ([int]$buf[$o + 1] + $d))
        $buf[$o + 2] = [byte](Cl ([int]$buf[$o + 2] + $d))
      } elseif ($Neutral) {
        $d = $rng.Next(-$amp, $amp + 1)
        $buf[$o]     = [byte](Cl ([int]$buf[$o] + $rng.Next(-$amp, $amp + 1)))
        $buf[$o + 1] = [byte](Cl ([int]$buf[$o + 1] + $d))
        $buf[$o + 2] = [byte](Cl ([int]$buf[$o + 2] + $d))
      } else {
        $buf[$o]     = [byte](Cl ([int]$buf[$o] + $rng.Next(-$amp, $amp + 1)))
        $buf[$o + 1] = [byte](Cl ([int]$buf[$o + 1] + $rng.Next(-$amp, $amp + 1)))
        $buf[$o + 2] = [byte](Cl ([int]$buf[$o + 2] + $rng.Next(-$amp, $amp + 1)))
      }
    }
  }
}

function Save-Tex($t, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap($t.W, $t.H, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $rect = New-Object System.Drawing.Rectangle(0, 0, $t.W, $t.H)
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadWrite, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  [System.Runtime.InteropServices.Marshal]::Copy($t.Buf, 0, $bd.Scan0, $t.Buf.Length) | Out-Null
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# ---------- shape helpers ----------
function Fill-Ellipse($t, [double]$cx, [double]$cy, [double]$rx, [double]$ry, [double]$deg, $rgb, [int]$a, [double]$noise) {
  $th = [double]$deg * [Math]::PI / 180.0; $ct = [Math]::Cos($th); $st = [Math]::Sin($th)
  $rm = [Math]::Max($rx, $ry) * (1.0 + $noise) + 1.0
  $x0 = [int][Math]::Max(0, $cx - $rm); $x1 = [int][Math]::Min($t.W - 1, $cx + $rm)
  $y0 = [int][Math]::Max(0, $cy - $rm); $y1 = [int][Math]::Min($t.H - 1, $cy + $rm)
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $dx = [double]$x - $cx; $dy = [double]$y - $cy
      $u = ($dx * $ct + $dy * $st); $v = (-$dx * $st + $dy * $ct)
      $rn = 1.0 + $noise * ([double]$rng.Next(-1, 2) - 1.0)
      $qx = $u / ($rx * $rn); $qy = $v / ($ry * $rn)
      if (($qx * $qx + $qy * $qy) -le 1.0) { Set-Pix $t $x $y $rgb $a }
    }
  }
}

function Fill-Tri($t, $p1, $p2, $p3, $rgb, [int]$a) {
  $x0 = [int][Math]::Max(0, [Math]::Min($p1[0], [Math]::Min($p2[0], $p3[0])))
  $x1 = [int][Math]::Min($t.W - 1, [Math]::Max($p1[0], [Math]::Max($p2[0], $p3[0])))
  $y0 = [int][Math]::Max(0, [Math]::Min($p1[1], [Math]::Min($p2[1], $p3[1])))
  $y1 = [int][Math]::Min($t.H - 1, [Math]::Max($p1[1], [Math]::Max($p2[1], $p3[1])))
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $d1 = ($x - $p1[0]) * ($p2[1] - $p1[1]) - ($y - $p1[1]) * ($p2[0] - $p1[0])
      $d2 = ($x - $p2[0]) * ($p3[1] - $p2[1]) - ($y - $p2[1]) * ($p3[0] - $p2[0])
      $d3 = ($x - $p3[0]) * ($p1[1] - $p3[1]) - ($y - $p3[1]) * ($p1[0] - $p3[0])
      $neg = ($d1 -lt 0) -or ($d2 -lt 0) -or ($d3 -lt 0)
      $pos = ($d1 -gt 0) -or ($d2 -gt 0) -or ($d3 -gt 0)
      if (-not ($neg -and $pos)) { Set-Pix $t $x $y $rgb $a }
    }
  }
}

function Fill-Poly($t, $pts, $rgb, [int]$a) {
  $x0 = 9999; $x1 = -1; $y0 = 9999; $y1 = -1
  foreach ($p in $pts) {
    if ($p[0] -lt $x0) { $x0 = $p[0] }; if ($p[0] -gt $x1) { $x1 = $p[0] }
    if ($p[1] -lt $y0) { $y0 = $p[1] }; if ($p[1] -gt $y1) { $y1 = $p[1] }
  }
  $x0 = [Math]::Max(0, $x0); $y0 = [Math]::Max(0, $y0)
  $x1 = [Math]::Min($t.W - 1, $x1); $y1 = [Math]::Min($t.H - 1, $y1)
  $n = $pts.Count
  for ($y = $y0; $y -le $y1; $y++) {
    for ($x = $x0; $x -le $x1; $x++) {
      $inside = $false
      $j = $n - 1
      for ($i = 0; $i -lt $n; $i++) {
        $yi = [double]$pts[$i][1]; $yj = [double]$pts[$j][1]
        if (($yi -gt $y) -ne ($yj -gt $y)) {
          $xt = [double]($pts[$j][0] - $pts[$i][0]) * ($y - $yi) / ($yj - $yi) + $pts[$i][0]
          if ($x -lt $xt) { $inside = -not $inside }
        }
        $j = $i
      }
      if ($inside) { Set-Pix $t $x $y $rgb $a }
    }
  }
}

function Draw-Walk($t, [int]$x, [int]$y, [int]$steps, [switch]$Horizontal, [int]$jitter, [int]$width, $rgb, [int]$a) {
  for ($s = 0; $s -lt $steps; $s++) {
    $j = $rng.Next(-$jitter, $jitter + 1)
    if ($Horizontal) {
      $yy = [Math]::Max(0, [Math]::Min($t.H - $width, $y + $j))
      for ($w2 = 0; $w2 -lt $width; $w2++) { Set-Pix $t $x ($yy + $w2) $rgb $a }
      $x++
    } else {
      $xx = [Math]::Max(0, [Math]::Min($t.W - $width, $x + $j))
      for ($w2 = 0; $w2 -lt $width; $w2++) { Set-Pix $t ($xx + $w2) $y $rgb $a }
      $y++
    }
  }
}

# Tryzub: simplified heraldic trident, filled silhouette, symmetric (left half
# mirrored), 4x supersampled. Row-constructible geometry in unit box (u right, v down).
function Tryzub-Mask([int]$bw, [int]$bh) {
  $S = 4
  $mw = $bw * $S; $mh = $bh * $S
  $mask = New-Object byte[] ($mw * $mh)
  # geometry (unit box): tuned so the silhouette fills ~20% of a 128x128 canvas
  $spikeHw = 0.072; $prongHw = 0.088; $spread = 0.37; $stemHw = 0.066; $footHw = 0.135
  for ($iy = 0; $iy -lt $mh; $iy++) {
    $v = [double]($iy + 0.5) / $mh
    for ($ix = 0; $ix -lt $mw; $ix++) {
      $u = [double]($ix + 0.5) / $mw
      $ac = [Math]::Abs($u - 0.5)
      $hit = $false
      if ($v -lt 0.10) { if ($ac -le ($spikeHw * ($v / 0.10))) { $hit = $true } }
      elseif ($v -lt 0.62) { if ($ac -le $spikeHw) { $hit = $true } }
      elseif ($v -lt 0.95) { if ($ac -le $stemHw) { $hit = $true } }
      else { if ($ac -le $footHw) { $hit = $true } }
      if (-not $hit -and $v -ge 0.12 -and $v -le 0.62) {
        $s = (0.62 - $v) / 0.50
        $xc = 0.45 - $spread * [Math]::Pow($s, 1.5)
        $hw = $prongHw * [Math]::Pow((1.0 - $s), 0.7)
        if (([Math]::Abs($u - $xc) -le $hw) -or ([Math]::Abs((1.0 - $u) - $xc) -le $hw)) { $hit = $true }
      }
      if ($hit) { $mask[$iy * $mw + $ix] = 1 }
    }
  }
  return $mask
}

function Apply-Tryzub($t, $mask, [int]$bw, [int]$bh, [int]$bx, [int]$by, $rgb) {
  for ($ty = 0; $ty -lt $bh; $ty++) {
    $py = $by + $ty
    if ($py -ge $t.H) { break }
    for ($tx = 0; $tx -lt $bw; $tx++) {
      $px = $bx + $tx
      if ($px -ge $t.W) { break }
      $sum = 0
      for ($j = 0; $j -lt 4; $j++) {
        for ($k = 0; $k -lt 4; $k++) { $sum += [int]$mask[($ty * 4 + $j) * (4 * $bw) + $tx * 4 + $k] }
      }
      if ($sum -le 0) { continue }
      # proper lerp toward stencil color: c*(1-cov) + stencil*cov
      $cov = [double]$sum / 16.0
      $o = ($py * $t.W + $px) * 4
      $inv = 1.0 - $cov
      $t.Buf[$o + 2] = [byte](Cl ([int]([double][int]$t.Buf[$o + 2] * $inv + [double]$rgb[0] * $cov)))
      $t.Buf[$o + 1] = [byte](Cl ([int]([double][int]$t.Buf[$o + 1] * $inv + [double]$rgb[1] * $cov)))
      $t.Buf[$o]     = [byte](Cl ([int]([double][int]$t.Buf[$o]     * $inv + [double]$rgb[2] * $cov)))
    }
  }
}

# ---------- day barracks ----------
function Build-T01 { # ubbarsslab: concrete slab, blue band 33% + yellow band 10%, seams, stains
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_CONC_M 255
  Add-Grain $t 13 0 127 -Luma
  $stain = @((Cl ([int](169 * 0.93))), (Cl ([int](174 * 0.93))), (Cl ([int](178 * 0.93))))
  for ($k = 0; $k -lt 6; $k++) {
    $sx = $rng.Next(4, 122); $sw = $rng.Next(2, 5)
    Fill-Rect $t $sx 0 ($sx + $sw - 1) 51 $stain 255
    Fill-Rect $t $sx 108 ($sx + $sw - 1) 127 $stain 255
  }
  Fill-Rows $t 52 94 $C_BLUE 255
  Fill-Rows $t 95 107 $C_YELLOW 255
  Add-Grain $t 4 52 107
  Fill-Rect $t 63 0 64 127 $C_SEAM_C 255
  Fill-Rect $t 0 41 127 42 $C_SEAM_C 255
  Fill-Rect $t 0 83 127 84 $C_SEAM_C 255
  Fill-Rect $t 0 118 127 119 $C_SEAM_C 255
  return $t
}

function Build-T02 { # utslab: plain concrete, 2px yellow mid line, seams, rain streaks
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_CONC_M 255
  Add-Grain $t 13 0 127 -Luma
  $rain = @((Cl ([int](169 * 0.92))), (Cl ([int](174 * 0.92))), (Cl ([int](178 * 0.92))))
  for ($k = 0; $k -lt 8; $k++) {
    $sx = $rng.Next(2, 124); $sw = $rng.Next(1, 3)
    Fill-Rect $t $sx 0 ($sx + $sw - 1) 127 $rain 255
  }
  Fill-Rect $t 63 0 64 127 $C_SEAM_C 255
  Fill-Rect $t 0 41 127 42 $C_SEAM_C 255
  Fill-Rect $t 0 83 127 84 $C_SEAM_C 255
  Fill-Rect $t 0 63 127 64 $C_YELLOW 255
  Add-Grain $t 4 63 64
  return $t
}

function Build-T03 { # utcloth2: off-white canvas, 2px weave rows, tryzub stencil ~20% area
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_CANVAS 255
  $buf = $t.Buf
  for ($y = 0; $y -lt 128; $y++) {
    $d = 4; if (($y % 4) -ge 2) { $d = -4 }
    for ($x = 0; $x -lt 128; $x++) {
      $o = ($y * 128 + $x) * 4
      $buf[$o] = [byte]([int]$buf[$o] + $d); $buf[$o + 1] = [byte]([int]$buf[$o + 1] + $d); $buf[$o + 2] = [byte]([int]$buf[$o + 2] + $d)
    }
  }
  Add-Grain $t 3 0 127 -Neutral
  # stencil bbox 128x118 at (0,0): bbox center (64,58.5) = ~4% above canvas center
  $mask = Tryzub-Mask 128 118
  Apply-Tryzub $t $mask 128 118 0 0 $C_OFFWH
  return $t
}

function Build-T04 { # utdrkwall: steel gray wall, vertical seams, scuffs, bottom grime
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_STEEL 255
  Add-Grain $t 4 0 127
  for ($k = 0; $k -lt 5; $k++) {
    Fill-Ellipse $t ($rng.Next(8, 112)) ($rng.Next(8, 86)) ($rng.Next(4, 8)) ($rng.Next(3, 5)) ($rng.Next(0, 360)) $C_SCUFF 255 0.25
  }
  Fill-Rows $t 109 127 $C_GNIM_K 255
  Add-Grain $t 4 109 127
  Fill-Rect $t 31 0 32 127 $C_SEAM_K 255
  Fill-Rect $t 63 0 64 127 $C_SEAM_K 255
  Fill-Rect $t 95 0 96 127 $C_SEAM_K 255
  return $t
}

function Build-T05 { # utgold: yellow trim, worn edges, blue stripe (widened for >=25% blue gate)
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_YELLOW 255
  Add-Grain $t 4 0 127
  Fill-Rows $t 46 81 $C_BLUE 255
  Add-Grain $t 4 46 81
  Fill-Rect $t 0 0 127 1 $C_GOLD_W 255
  Fill-Rect $t 0 126 127 127 $C_GOLD_W 255
  Fill-Rect $t 0 0 1 127 $C_GOLD_W 255
  Fill-Rect $t 126 0 127 127 $C_GOLD_W 255
  for ($k = 0; $k -lt 14; $k++) {
    $side = $rng.Next(0, 4); $p = $rng.Next(6, 118); $ln = $rng.Next(4, 10)
    switch ($side) {
      0 { Fill-Rect $t $p 2 ($p + $ln) 3 $C_GOLD_D 255 }
      1 { Fill-Rect $t $p 124 ($p + $ln) 125 $C_GOLD_D 255 }
      2 { Fill-Rect $t 2 $p 3 ($p + $ln) $C_GOLD_D 255 }
      3 { Fill-Rect $t 124 $p 125 ($p + $ln) $C_GOLD_D 255 }
    }
  }
  for ($k = 0; $k -lt 22; $k++) {
    $sy = $rng.Next(4, 44); if ($rng.Next(0, 2) -eq 1) { $sy = $rng.Next(84, 122) }
    $sx = $rng.Next(4, 116); $ln = $rng.Next(3, 9)
    Fill-Rect $t $sx $sy ($sx + $ln) ($sy + $rng.Next(0, 2)) $C_SCR 255
  }
  return $t
}

function Build-T06 { # utmetroof: corrugated roof, 16px ribs, wear, yellow stripe + blue edge
  $t = New-Tex 128 128
  for ($y = 0; $y -lt 128; $y++) {
    for ($x = 0; $x -lt 128; $x++) {
      $m = $x % 16
      if ($m -le 2) { $c = $C_ROOF_L } elseif ($m -le 5) { $c = $C_ROOF_D }
      elseif ($m -eq 15) { $c = $C_ROOF_S } else { $c = $C_ROOF }
      Set-Pix $t $x $y $c 255
    }
  }
  Add-Grain $t 3 0 127
  for ($k = 0; $k -lt 4; $k++) {
    Fill-Ellipse $t ($rng.Next(12, 116)) ($rng.Next(12, 100)) ($rng.Next(4, 8)) ($rng.Next(3, 6)) ($rng.Next(0, 360)) $C_WEAR 255 0.3
  }
  Fill-Rows $t 108 116 $C_YELLOW 255
  Add-Grain $t 4 108 116
  Fill-Rows $t 118 127 $C_BLUE 255
  Add-Grain $t 4 118 127
  return $t
}

function Build-T07 { # utredmetal: blue panel, 2x2 seams, bottom grime, scratches, yellow stripe
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_BLUE 255
  Add-Grain $t 4 0 127
  Fill-Rect $t 63 0 64 127 $C_BLUE_D 255
  Fill-Rect $t 0 63 127 64 $C_BLUE_D 255
  Fill-Rows $t 115 127 $C_GNIM 255
  Add-Grain $t 4 115 127
  Fill-Rows $t 57 66 $C_YELLOW 255
  Add-Grain $t 4 57 66
  for ($k = 0; $k -lt 26; $k++) {
    $sy = $rng.Next(4, 110); $sx = $rng.Next(4, 116); $ln = $rng.Next(3, 9)
    Fill-Rect $t $sx $sy ($sx + $ln) ($sy + $rng.Next(0, 2)) $C_BLUE_S 255
  }
  return $t
}

function Build-T08 { # cbmowell01: weathered concrete cistern, seams, blue ring (widened for >=25% gate)
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_CONC_W 255
  Add-Grain $t 12 0 127 -Luma
  Fill-Rect $t 31 0 32 127 $C_SEAM_W 255
  Fill-Rect $t 63 0 64 127 $C_SEAM_W 255
  Fill-Rect $t 95 0 96 127 $C_SEAM_W 255
  Fill-Rows $t 92 127 $C_BLUE 255
  Add-Grain $t 4 92 127
  for ($k = 0; $k -lt 8; $k++) {
    $sy = $rng.Next(94, 124); $sx = $rng.Next(4, 118); $ln = $rng.Next(3, 7)
    Fill-Rect $t $sx $sy ($sx + $ln) ($sy + $rng.Next(1, 3)) $C_RAW 255
  }
  for ($k = 0; $k -lt 4; $k++) {
    $sy = $rng.Next(6, 88); $sx = $rng.Next(4, 118); $ln = $rng.Next(3, 7)
    Fill-Rect $t $sx $sy ($sx + $ln) ($sy + $rng.Next(1, 3)) $C_RAW 255
  }
  return $t
}

function Build-T09 { # lakedusk: still water, vertical gradient (only gradient allowed), ripples
  $t = New-Tex 128 128
  for ($y = 0; $y -lt 128; $y++) {
    $ft = [double]$y / 127.0
    # NOTE: [int] in this PS build ROUNDS (not truncates) - do not add +0.5
    $c = @((Cl ([int](51 + (42 - 51) * $ft))), (Cl ([int](64 + (54 - 64) * $ft))), (Cl ([int](78 + (68 - 78) * $ft))))
    Fill-Rows $t $y $y $c 255
  }
  foreach ($ry in @(30, 58, 86, 110)) {
    for ($x = 0; $x -lt 128; $x++) {
      $d = $rng.Next(-2, 3)
      Set-Pix $t $x $ry @((Cl (70 + $d)), (Cl (88 + $d)), (Cl (106 + $d))) 255
    }
  }
  return $t
}

function Build-T10 { # housecolor_khan_d: light neutral, 16px +/-10% lightness cells, blue repaint patches
  $t = New-Tex 128 128
  $cell = New-Object double[] 64
  for ($i = 0; $i -lt 64; $i++) { $cell[$i] = 1.0 + ([double]$rng.Next(-10, 11)) / 100.0 }
  for ($y = 0; $y -lt 128; $y++) {
    for ($x = 0; $x -lt 128; $x++) {
      # Floor for true 16px cells ([int] here rounds, which would skew the grid)
      $cy2 = [int][Math]::Floor([double]$y / 16.0)
      $cx2 = [int][Math]::Floor([double]$x / 16.0)
      $f = $cell[$cy2 * 8 + $cx2]
      $c = @((Cl ([int](200 * $f))), (Cl ([int](204 * $f))), (Cl ([int](208 * $f))))
      Set-Pix $t $x $y $c 255
    }
  }
  $buf = $t.Buf
  foreach ($p in @(@(12, 10, 36, 28), @(78, 58, 32, 40), @(8, 84, 26, 22))) {
    for ($y = $p[1]; $y -lt $p[1] + $p[3]; $y++) {
      for ($x = $p[0]; $x -lt $p[0] + $p[2]; $x++) {
        $o = ($y * 128 + $x) * 4
        $buf[$o + 2] = [byte](Cl ([int](0.8 * [int]$buf[$o + 2] + 0.5)))
        $buf[$o + 1] = [byte](Cl ([int](0.8 * [int]$buf[$o + 1] + 0.2 * 87 + 0.5)))
        $buf[$o]     = [byte](Cl ([int](0.8 * [int]$buf[$o]     + 0.2 * 183 + 0.5)))
      }
    }
  }
  return $t
}

function Build-T11 { # wirey: mesh, 2px wires every 8px, highlight on horizontal wire tops
  $t = New-Tex 64 64
  for ($x = 0; $x -lt 64; $x += 8) { Fill-Rect $t $x 0 ($x + 1) 63 $C_WIRE 255 }
  for ($y = 0; $y -lt 64; $y += 8) {
    Fill-Rect $t 0 $y 63 ($y + 1) $C_WIRE 255
    Fill-Rect $t 0 $y 63 $y $C_WIRE_H 255
  }
  return $t
}

function Build-T12 { # wirey1: cross brace. NOTE: diagonals 4px + center post 4px (spec said
  # 2px) so the texture meets the >=15% opaque wire gate (2px wires measure ~9%).
  $t = New-Tex 64 64
  for ($x = 0; $x -lt 64; $x++) {
    for ($dy = -1; $dy -le 2; $dy++) {
      $y1 = $x + $dy; $y2 = 63 - $x + $dy
      if ($y1 -ge 0 -and $y1 -lt 64) { Set-Pix $t $x $y1 $C_WIRE 255 }
      if ($y2 -ge 0 -and $y2 -lt 64) { Set-Pix $t $x $y2 $C_WIRE 255 }
    }
  }
  Fill-Rect $t 30 0 33 63 $C_WIRE 255
  return $t
}

function Build-T13 { # wirey2: verticals every 8px + 3px top rail
  $t = New-Tex 64 64
  for ($x = 0; $x -lt 64; $x += 8) { Fill-Rect $t $x 0 ($x + 1) 63 $C_WIRE 255 }
  Fill-Rect $t 0 0 63 2 $C_RAIL 255
  return $t
}

# ---------- rubble set ----------
function New-Chunk($cx, $cy, $rscale) {
  # angular debris polygon: center + 5-7 vertices at random angles/radii
  $n = $rng.Next(5, 8)
  $ang0 = $rng.NextDouble() * 6.283
  $pts = @()
  for ($i = 0; $i -lt $n; $i++) {
    $a = $ang0 + ([double]$i / $n) * 6.283 + ([double]$rng.Next(-25, 26)) / 100.0
    $r = $rscale * (0.55 + 0.45 * $rng.NextDouble())
    # [int] rounds here - nearest-int vertex, no +0.5
    $pts += ,@(([int]($cx + $r * [Math]::Cos($a))), ([int]($cy + $r * [Math]::Sin($a))))
  }
  return $pts
}

function Build-T14 { # aametalwall_e: destroyed metal wall, burns, torn flaps, voids
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_ASH 255
  Add-Grain $t 4 0 127
  Fill-Tri $t @(20, 30) @(52, 18) @(40, 58) $C_SCUFF 255
  Fill-Tri $t @(88, 70) @(118, 82) @(96, 112) $C_SCUFF 255
  Fill-Tri $t @(10, 96) @(38, 104) @(24, 126) $C_SCUFF 255
  Fill-Ellipse $t 35 35 30 20 20 $C_BURN 255 0.10
  Fill-Ellipse $t 95 90 26 18 -15 $C_BURN 255 0.10
  Fill-Ellipse $t 100 25 18 14 30 $C_BURN 255 0.10
  Fill-Ellipse $t 20 85 16 13 0 $C_BURN 255 0.10
  Fill-Ellipse $t 62 48 7 6 0 $C_VOID 255 0.15
  Fill-Ellipse $t 18 108 6 5 0 $C_VOID 255 0.15
  Fill-Ellipse $t 105 55 8 7 0 $C_VOID 255 0.15
  return $t
}

function Build-T15 { # utcloth_e: burned canvas, char blobs, torn rips (no weave)
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_SCUFF 255
  Add-Grain $t 4 0 127
  Fill-Ellipse $t 30 32 22 16 15 $C_BURN 255 0.12
  Fill-Ellipse $t 95 45 20 15 -20 $C_BURN 255 0.12
  Fill-Ellipse $t 58 92 28 20 10 $C_BURN 255 0.12
  Fill-Ellipse $t 14 84 13 11 0 $C_BURN 255 0.12
  Fill-Ellipse $t 112 112 14 11 0 $C_BURN 255 0.12
  Fill-Ellipse $t 70 18 12 10 0 $C_BURN 255 0.12
  for ($k = 0; $k -lt 3; $k++) {
    $sx = $rng.Next(12, 116)
    Draw-Walk $t $sx 0 $rng.Next(90, 128) -jitter 2 ($rng.Next(3, 6)) $C_CHAR 255
  }
  return $t
}

function Build-T16 { # utconcroof_ds: cracked concrete roof, chunk voids, rebar, 2-stage scorch
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_DKR 255
  # scorch: outer 15% black blend (spec) + inner 55% core (dark-coverage gate)
  foreach ($b in @(@(40, 32, 36, 26, 15), @(96, 82, 38, 28, -18), @(62, 114, 28, 20, 8))) {
    Fill-Ellipse $t ([double]$b[0]) ([double]$b[1]) ([double]$b[2]) ([double]$b[3]) ([double]$b[4]) @(93, 98, 104) 255 0.08
    Fill-Ellipse $t ([double]$b[0]) ([double]$b[1]) ([double]($b[2] * 0.75)) ([double]($b[3] * 0.75)) ([double]$b[4]) @(42, 45, 47) 255 0.08
  }
  Add-Grain $t 4 0 127
  Draw-Walk $t 0 40 128 -Horizontal -jitter 2 2 $C_ASH 255
  Draw-Walk $t 30 0 128 -jitter 2 2 $C_ASH 255
  Draw-Walk $t 127 20 110 -Horizontal -jitter 2 2 $C_ASH 255
  Draw-Walk $t 8 96 60 -Horizontal -jitter 2 2 $C_ASH 255
  Draw-Walk $t 78 55 70 -jitter 2 2 $C_ASH 255
  # broken chunk voids (angular)
  Fill-Poly $t (@(16, 44), @(44, 40), @(52, 58), @(38, 74), @(14, 70)) $C_CHAR 255
  Fill-Poly $t (@(78, 26), @(108, 22), @(118, 40), @(102, 56), @(82, 50)) $C_CHAR 255
  Fill-Poly $t (@(54, 86), @(84, 82), @(94, 100), @(78, 116), @(52, 110)) $C_CHAR 255
  # rebar dots along the vertical crack
  for ($y = 6; $y -lt 122; $y += 10) {
    $xx = 30 + $rng.Next(-1, 2)
    Fill-Rect $t $xx $y ($xx + 1) ($y + 1) $C_SCUFF 255
  }
  return $t
}

function Build-T17 { # utdrkwall_ds: destroyed dark wall, big burn upper right, crack, broken bottom
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_STEEL 255
  Add-Grain $t 4 0 127
  Fill-Ellipse $t 95 32 48 36 -20 $C_BURN 255 0.10
  Draw-Walk $t 40 0 128 -jitter 2 2 $C_VOID 255
  for ($k = 0; $k -lt 8; $k++) {
    # NOTE: values precomputed - this PS build mis-parses arithmetic inside @(...)
    $nx = $rng.Next(2, 120); $nw = $rng.Next(10, 22); $nd = $rng.Next(8, 18)
    $w2 = $nx + $nw
    $d1 = $rng.Next(1, 5); $d2 = $rng.Next(1, 4); $d3 = $rng.Next(4, 9)
    $px3 = $w2 - $d1; $py3 = 127 - $nd
    $px4 = $nx + $d2; $py4 = 127 - $d3
    Fill-Poly $t (@($nx, 127), @($w2, 127), @($px3, $py3), @($px4, $py4)) $C_VOID 255
  }
  return $t
}

function Build-T18 { # utlilwall_es 128x32: destroyed strip, 2 voids, scorch streaks
  $t = New-Tex 128 32
  Fill-Rect $t 0 0 127 31 $C_ASH 255
  Add-Grain $t 4 0 31
  Fill-Poly $t (@(18, 10), @(40, 6), @(46, 18), @(34, 26), @(16, 22)) $C_CHAR 255
  Fill-Poly $t (@(86, 8), @(108, 12), @(112, 24), @(94, 28), @(84, 18)) $C_CHAR 255
  for ($k = 0; $k -lt 4; $k++) {
    $sy = $rng.Next(4, 28); $sx = $rng.Next(2, 100); $ln = $rng.Next(30, 60)
    Fill-Rect $t $sx $sy ($sx + $ln) ($sy + 1) $C_STRK 255
  }
  return $t
}

function Build-T19 { # utmetroof_ds: destroyed corrugated roof, dark ribs, kinks, scorch, torn gaps
  $t = New-Tex 128 128
  for ($y = 0; $y -lt 128; $y++) {
    for ($x = 0; $x -lt 128; $x++) {
      $off = 0
      if (($x -ge 32) -and ($x -lt 48) -and ($y -ge 40) -and ($y -lt 48)) { $off = 3 }
      if (($x -ge 80) -and ($x -lt 96) -and ($y -ge 80) -and ($y -lt 88)) { $off = -2 }
      $m = ($x + $off) % 16
      if ($m -lt 0) { $m += 16 }
      if ($m -le 2) { $c = $C_RIB_H } elseif ($m -le 5) { $c = $C_RIB_S }
      elseif ($m -eq 15) { $c = $C_RIB_K } else { $c = $C_SCUFF }
      Set-Pix $t $x $y $c 255
    }
  }
  Add-Grain $t 4 0 127
  Fill-Ellipse $t 30 30 28 22 18 $C_BURN 255 0.10
  Fill-Ellipse $t 96 96 36 28 -15 $C_BURN 255 0.10
  Fill-Ellipse $t 66 16 20 16 25 $C_BURN 255 0.10
  Fill-Tri $t @(48, 52) @(66, 58) @(56, 76) $C_VOID 255
  Fill-Tri $t @(104, 38) @(120, 48) @(108, 60) $C_VOID 255
  return $t
}

function Build-T20 { # utwallg_rs: rubble field, concrete chunks, dark gaps, ~4% blue paint flakes
  $t = New-Tex 128 128
  Fill-Rect $t 0 0 127 127 $C_ASH 255
  Add-Grain $t 4 0 127
  for ($k = 0; $k -lt 7; $k++) {
    Fill-Ellipse $t ($rng.Next(10, 118)) ($rng.Next(10, 118)) ($rng.Next(10, 22)) ($rng.Next(8, 16)) ($rng.Next(0, 360)) $C_CHAR 255 0.25
  }
  for ($k = 0; $k -lt 16; $k++) {
    $rs = $rng.Next(5, 13)
    $cx = $rng.Next(10, 118); $cy = $rng.Next(10, 118)
    $c = $C_DKR; if ($rng.Next(0, 2) -eq 1) { $c = $C_DKR2 }
    Fill-Poly $t (New-Chunk $cx $cy $rs) $c 255
  }
  for ($k = 0; $k -lt 22; $k++) {
    $cx = $rng.Next(6, 122); $cy = $rng.Next(6, 122)
    $fr = 3.5 + $rng.NextDouble() * 1.5
    Fill-Poly $t (New-Chunk $cx $cy $fr) $C_BLUE 255
  }
  return $t
}

# ---------- driver ----------
$jobs = @(
  @('ubbarsslab.png', 'Build-T01'), @('utslab.png', 'Build-T02'),
  @('utcloth2.png', 'Build-T03'), @('utdrkwall.png', 'Build-T04'),
  @('utgold.png', 'Build-T05'), @('utmetroof.png', 'Build-T06'),
  @('utredmetal.png', 'Build-T07'), @('cbmowell01.png', 'Build-T08'),
  @('lakedusk.png', 'Build-T09'), @('housecolor_khan_d.png', 'Build-T10'),
  @('wirey.png', 'Build-T11'), @('wirey1.png', 'Build-T12'),
  @('wirey2.png', 'Build-T13'), @('aametalwall_e.png', 'Build-T14'),
  @('utcloth_e.png', 'Build-T15'), @('utconcroof_ds.png', 'Build-T16'),
  @('utdrkwall_ds.png', 'Build-T17'), @('utlilwall_es.png', 'Build-T18'),
  @('utmetroof_ds.png', 'Build-T19'), @('utwallg_rs.png', 'Build-T20')
)
$sw = [System.Diagnostics.Stopwatch]::StartNew()
foreach ($j in $jobs) {
  $t = & (Get-Command $j[1])
  $path = Join-Path $out $j[0]
  Save-Tex $t $path
  "{0,-24} {1}x{2}" -f $j[0], $t.W, $t.H
}
$sw.Stop()
"done: $($jobs.Count) textures -> $out  ({0:N0} ms)" -f $sw.ElapsedMilliseconds
