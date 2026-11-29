# AD-emblem-build.ps1 -- crop the roundel from ukr_cb_logo.tga, downscale to 48x48,
# write a 48x48 TGA + PNG preview, and measure whether the trident still reads.
# Pure ASCII. No image is read into an agent context by this script.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing

$src = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
$img = ReadTga $src
$w = $img.W; $h = $img.H; $px = $img.Px

# ---- 1. precise ring extent (gold OR navy = 'emblem ink') ----
function IsInk([int]$v) {
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
  return (($mx - $mn) -gt 40) -or ($mx -gt 110)
}
$mnx = 99999; $mxx = -1; $mny = 99999; $mxy = -1
for ($y = 0; $y -lt $h; $y++) {
  $row = $y * $w
  for ($x = 0; $x -lt $w; $x++) {
    if (IsInk $px[$row + $x]) {
      if ($x -lt $mnx) { $mnx = $x }; if ($x -gt $mxx) { $mxx = $x }
      if ($y -lt $mny) { $mny = $y }; if ($y -gt $mxy) { $mxy = $y }
    }
  }
}
$ew = $mxx - $mnx + 1; $eh = $mxy - $mny + 1
$ecx = ($mnx + $mxx) / 2.0; $ecy = ($mny + $mxy) / 2.0
"ROUNDEL ink bbox: x=$mnx..$mxx (w=$ew)  y=$mny..$mxy (h=$eh)"
"  centre=($ecx,$ecy)   aspect w/h = $([math]::Round($ew / $eh, 3))"
if ([math]::Abs($ew - $eh) -gt 4) { "  WARNING: source roundel is an ELLIPSE ($ew x $eh), not a circle." }

# ---- 2. square crop, side = max(w,h) + margin, centred on the roundel ----
$side = [Math]::Max($ew, $eh) + 10
$cx0 = [int][Math]::Round($ecx - $side / 2.0)
$cy0 = [int][Math]::Round($ecy - $side / 2.0)
# clamp inside the texture
if ($cx0 -lt 0) { $cx0 = 0 }
if ($cy0 -lt 0) { $cy0 = 0 }
if (($cx0 + $side) -gt $w) { $cx0 = $w - $side }
if (($cy0 + $side) -gt $h) { $cy0 = $h - $side }
"CROP square: x=$cx0..$($cx0 + $side - 1)  y=$cy0..$($cy0 + $side - 1)  side=$side"

# ---- 3. area-average box downscale to 48x48 ----
$dst = 48
$out = New-Object 'int[]' ($dst * $dst)
$scale = [double]$side / $dst
for ($dy = 0; $dy -lt $dst; $dy++) {
  for ($dx = 0; $dx -lt $dst; $dx++) {
    $sx0 = $cx0 + [int][Math]::Floor($dx * $scale)
    $sy0 = $cy0 + [int][Math]::Floor($dy * $scale)
    $sx1 = $cx0 + [int][Math]::Floor(($dx + 1) * $scale)
    $sy1 = $cy0 + [int][Math]::Floor(($dy + 1) * $scale)
    if ($sx1 -le $sx0) { $sx1 = $sx0 + 1 }
    if ($sy1 -le $sy0) { $sy1 = $sy0 + 1 }
    $sr = 0.0; $sg = 0.0; $sb = 0.0; $n = 0
    for ($y = $sy0; $y -lt $sy1; $y++) {
      $row = $y * $w
      for ($x = $sx0; $x -lt $sx1; $x++) {
        $v = $px[$row + $x]
        $sb += ($v -band 0xFF); $sg += (($v -shr 8) -band 0xFF); $sr += (($v -shr 16) -band 0xFF); $n++
      }
    }
    $ar = [int][Math]::Round($sr / $n); $ag = [int][Math]::Round($sg / $n); $ab = [int][Math]::Round($sb / $n)
    # opaque: the picker draws on a dark panel, no alpha wanted
    $out[$dy * $dst + $dx] = (255 -shl 24) -bor ($ar -shl 16) -bor ($ag -shl 8) -bor $ab
  }
}

$outTga = Join-Path $PSScriptRoot 'UkrFactionEmblem48.tga'
WriteTga32 $outTga $dst $dst $out
"WROTE $outTga  ($([int]((Get-Item $outTga).Length)) bytes)"

# ---- 4. measure the 48x48 result ----
$colours = New-Object 'System.Collections.Generic.HashSet[int]'
$gold = 0; $navy = 0; $dark = 0; $alphaZero = 0
$lsum = 0.0
$gMinX = 999; $gMaxX = -1; $gMinY = 999; $gMaxY = -1
for ($y = 0; $y -lt $dst; $y++) {
  for ($x = 0; $x -lt $dst; $x++) {
    $v = $out[$y * $dst + $x]
    $null = $colours.Add($v)
    $a = ($v -shr 24) -band 0xFF; if ($a -eq 0) { $alphaZero++ }
    $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
    $lsum += ($r * 0.3 + $g * 0.59 + $b * 0.11)
    if (($r -gt 140) -and ($g -gt 100) -and ($b -lt 110) -and ($r -gt ($b + 60))) {
      $gold++
      if ($x -lt $gMinX) { $gMinX = $x }; if ($x -gt $gMaxX) { $gMaxX = $x }
      if ($y -lt $gMinY) { $gMinY = $y }; if ($y -gt $gMaxY) { $gMaxY = $y }
    } elseif (($b -gt 70) -and ($b -gt ($r + 30))) { $navy++ } else { $dark++ }
  }
}
$tot = $dst * $dst
"48x48 RESULT: colours=$($colours.Count)  alphaZero=$alphaZero  meanLum=$([math]::Round($lsum / $tot, 1))"
"  gold={0} ({1}%)  navy={2} ({3}%)  otherdark={4} ({5}%)" -f $gold, [math]::Round(100 * $gold / $tot, 1), $navy, [math]::Round(100 * $navy / $tot, 1), $dark, [math]::Round(100 * $dark / $tot, 1)
"  gold ink bbox in 48x48: x=$gMinX..$gMaxX  y=$gMinY..$gMaxY"

# edge density as a "does it read" proxy (Sobel-ish gradient magnitude)
$esum = 0.0; $ecnt = 0
for ($y = 1; $y -lt ($dst - 1); $y++) {
  for ($x = 1; $x -lt ($dst - 1); $x++) {
    $l = @()
    foreach ($oy in -1, 0, 1) {
      foreach ($ox in -1, 0, 1) {
        $v = $out[($y + $oy) * $dst + ($x + $ox)]
        $l += ((($v -shr 16) -band 0xFF) * 0.3 + (($v -shr 8) -band 0xFF) * 0.59 + ($v -band 0xFF) * 0.11)
      }
    }
    $gx = ($l[0] + 2 * $l[3] + $l[6]) - ($l[2] + 2 * $l[5] + $l[8])
    $gy = ($l[0] + 2 * $l[1] + $l[2]) - ($l[6] + 2 * $l[7] + $l[8])
    $esum += [Math]::Sqrt($gx * $gx + $gy * $gy); $ecnt++
  }
}
"  edge energy = $([math]::Round($esum / $ecnt, 2))  (cameos rank 2.5-9.2; <2 = blob)"

# ---- 5. PNG preview for human eyes (48x48, tiny) ----
$png = Join-Path $PSScriptRoot 'UkrFactionEmblem48.png'
$bmp = New-Object System.Drawing.Bitmap($dst, $dst)
for ($y = 0; $y -lt $dst; $y++) {
  for ($x = 0; $x -lt $dst; $x++) {
    $v = $out[$y * $dst + $x]
    $c = [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF)
    $bmp.SetPixel($x, $y, $c)
  }
}
$bmp.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"WROTE $png"

# ---- 6. report the exact MappedImage block ----
""
"---- MappedImage block (lane L8) ----"
@"
MappedImage UkrFactionEmblem
  Texture = ukr_cb_logo.tga
  TextureWidth = 256
  TextureHeight = 128
  Coords = Left:$cx0 Top:$cy0 Right:$($cx0 + $side) Bottom:$($cy0 + $side)
  Status = NONE
End
"@
