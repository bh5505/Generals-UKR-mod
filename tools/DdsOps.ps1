# DdsOps.ps1 - DXT1/DXT5 decode, TGA read/write, pixel helpers for the Ukraine livery pipeline.
# All pixel arrays are [int] ARGB (0xAARRGGBB), top-down row-major.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function U16([byte[]]$b, [int]$o) { return [int]$b[$o] -bor ([int]$b[$o+1] -shl 8) }
function U32b([byte[]]$b, [int]$o) { return ([int]$b[$o]) -bor ([int]$b[$o+1] -shl 8) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+3] -shl 24) }

function B565toRGB([int]$c) {
  $r5 = ($c -shr 11) -band 0x1F; $g6 = ($c -shr 5) -band 0x3F; $b5 = $c -band 0x1F
  return @((($r5 -shl 3) -bor ($r5 -shr 2)), (($g6 -shl 2) -bor ($g6 -shr 3)), (($b5 -shl 3) -bor ($b5 -shr 2)))
}

function DecodeDxt5Alpha([byte[]]$b, [int]$off) {
  # exact game algorithm (ddsfile.cpp Get_4x4_Block DXT5 case): A0/A1 = bytes 0/1, 16 x 3-bit indices in bytes 2-7
  $a0 = $b[$off]
  $a1 = $b[$off + 1]
  $tab = New-Object 'int[]' 8
  if ($a0 -gt $a1) {
    $tab[0] = $a0
    $tab[1] = [int]((6 * $a0 + 1 * $a1 + 3) / 7)
    $tab[2] = [int]((5 * $a0 + 2 * $a1 + 3) / 7)
    $tab[3] = [int]((4 * $a0 + 3 * $a1 + 3) / 7)
    $tab[4] = [int]((3 * $a0 + 4 * $a1 + 3) / 7)
    $tab[5] = [int]((2 * $a0 + 5 * $a1 + 3) / 7)
    $tab[6] = [int]((1 * $a0 + 6 * $a1 + 3) / 7)
    $tab[7] = $a1
  } else {
    $tab[0] = $a0
    $tab[1] = [int]((4 * $a0 + 1 * $a1 + 2) / 5)
    $tab[2] = [int]((3 * $a0 + 2 * $a1 + 2) / 5)
    $tab[3] = [int]((2 * $a0 + 3 * $a1 + 2) / 5)
    $tab[4] = [int]((1 * $a0 + 4 * $a1 + 2) / 5)
    $tab[5] = $a1
    $tab[6] = 0
    $tab[7] = 255
  }
  $ix = New-Object 'int[]' 16
  for ($a = 0; $a -lt 2; $a++) {
    $q = $off + 2 + $a * 3
    $ix[$a * 8 + 0] = $b[$q] -band 0x7
    $ix[$a * 8 + 1] = ($b[$q] -shr 3) -band 0x7
    $ix[$a * 8 + 2] = (($b[$q] -shr 6) -band 3) -bor (($b[$q + 1] -band 1) -shl 2)
    $ix[$a * 8 + 3] = ($b[$q + 1] -shr 1) -band 0x7
    $ix[$a * 8 + 4] = ($b[$q + 1] -shr 4) -band 0x7
    $ix[$a * 8 + 5] = (($b[$q + 1] -shr 7) -band 1) -bor (($b[$q + 2] -band 3) -shl 1)
    $ix[$a * 8 + 6] = ($b[$q + 2] -shr 2) -band 0x7
    $ix[$a * 8 + 7] = ($b[$q + 2] -shr 5) -band 0x7
  }
  $out = New-Object 'int[]' 16
  for ($i = 0; $i -lt 16; $i++) { $out[$i] = $tab[$ix[$i]] }
  return $out
}

function DecodeDxt1Block([byte[]]$b, [int]$off) {
  $c0 = U16 $b $off; $c1 = U16 $b ($off + 2)
  $bits = U32b $b ($off + 4)
  $p0 = B565toRGB $c0; $p1 = B565toRGB $c1
  if ($c0 -gt $c1) {
    $p2 = @([int](($p0[0]*2 + $p1[0]) / 3), [int](($p0[1]*2 + $p1[1]) / 3), [int](($p0[2]*2 + $p1[2]) / 3))
    $p3 = @([int](($p0[0] + $p1[0]*2) / 3), [int](($p0[1] + $p1[1]*2) / 3), [int](($p0[2] + $p1[2]*2) / 3))
  } else {
    $p2 = @([int](($p0[0] + $p1[0]) / 2), [int](($p0[1] + $p1[1]) / 2), [int](($p0[2] + $p1[2]) / 2))
    $p3 = @(0, 0, 0)
  }
  $pal = @($p0, $p1, $p2, $p3)
  $out = New-Object 'int[]' 16
  $trans = [bool]($c0 -le $c1)
  for ($i = 0; $i -lt 16; $i++) {
    $idx = ($bits -shr ($i * 2)) -band 3
    $c = $pal[$idx]
    $a = if (($trans -and $idx -eq 3)) { 0 } else { 255 }
    $out[$i] = ($a -shl 24) -bor ($c[0] -shl 16) -bor ($c[1] -shl 8) -bor $c[2]
  }
  return $out
}

# ---------- read DXT1 DDS (decodes all mip levels found) ----------
function ReadDds([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  if (($b[0] -ne 0x44) -or ($b[1] -ne 0x44) -or ($b[2] -ne 0x53) -or ($b[3] -ne 0x20)) { throw "not DDS: $path" }
  $w = U32b $b 16; $h = U32b $b 12
  # game legacy layout (LegacyDDSURFACEDESC2): PF size @0x4C, flags @0x50, fourCC @0x54, data @128
  # standard layout fallback: PF size @0x20, flags @0x24, fourCC @0x28
  $cc = ''
  $pfFlags = U32b $b 80
  if ($pfFlags -band 4) { $cc = [System.Text.Encoding]::ASCII.GetString($b, 84, 4) -replace "\0", '' }
  if ($cc -ne 'DXT1' -and (U32b $b 36 -band 4)) { $cc = [System.Text.Encoding]::ASCII.GetString($b, 40, 4) -replace "\0", '' }
  if (($cc -ne 'DXT1') -and ($cc -ne 'DXT5')) { throw "unsupported DXT format '$cc' for $path" }
  $isDxt5 = $cc -eq 'DXT5'
  $dataOff = 128
  $levels = New-Object System.Collections.Generic.List[object]
  $cw = $w; $ch = $h; $consumed = 0
  while ($true) {
    $bw = [int][Math]::Ceiling($cw / 4.0); $bh = [int][Math]::Ceiling($ch / 4.0)
    $blockBytes = $bw * $bh * $(if ($isDxt5) { 16 } else { 8 })
    if ($consumed + $blockBytes -gt ($b.Length - $dataOff)) { break }
    $px = New-Object 'int[]' ($cw * $ch)
    for ($by = 0; $by -lt $bh; $by++) {
      for ($bx = 0; $bx -lt $bw; $bx++) {
        $boff = $dataOff + $consumed + ($by * $bw + $bx) * $(if ($isDxt5) { 16 } else { 8 })
        if ($isDxt5) {
          $alphas = DecodeDxt5Alpha $b $boff
          $blk = DecodeDxt1Block $b ($boff + 8)
          for ($i = 0; $i -lt 16; $i++) {
            $c = ($blk[$i] -band 0x00FFFFFF) -bor (($alphas[$i] -shl 24) -band 0xFF000000)
            $lx = $bx * 4 + ($i % 4); $ly = $by * 4 + [int]($i / 4)
            if ($lx -lt $cw -and $ly -lt $ch) { $px[$ly * $cw + $lx] = $c }
          }
        } else {
          $blk = DecodeDxt1Block $b $boff
          for ($i = 0; $i -lt 16; $i++) {
            $lx = $bx * 4 + ($i % 4); $ly = $by * 4 + [int]($i / 4)
            if ($lx -lt $cw -and $ly -lt $ch) { $px[$ly * $cw + $lx] = $blk[$i] }
          }
        }
      }
    }
    $levels.Add($px)
    $consumed += $blockBytes
    $nw = [int][Math]::Ceiling($cw / 2.0); $nh = [int][Math]::Ceiling($ch / 2.0)
    if ($nw -lt 1) { $nw = 1 }; if ($nh -lt 1) { $nh = 1 }
    if ($nw -eq $cw -and $nh -eq $ch) { break }
    $cw = $nw; $ch = $nh
    if ($levels.Count -ge 16) { break }
  }
  return @{ W = $w; H = $h; Levels = $levels; Cc = $cc }
}

# ---------- read 24/32-bit uncompressed TGA (bottom-up or top-down origin) ----------
function ReadTga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  if ($b.Length -lt 18) { throw "bad TGA: $path" }
  $type = $b[2]
  if (($type -ne 2) -and ($type -ne 3)) { throw "TGA type $type unsupported: $path" }
  $w = U16 $b 12; $h = U16 $b 14
  $bpp = $b[16]
  if (($bpp -ne 24) -and ($bpp -ne 32)) { throw "TGA bpp $bpp unsupported: $path" }
  $desc = $b[17]
  $originTop = [bool]($desc -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += 256 * 4 }
  $hasA = $bpp -eq 32
  $px = New-Object 'int[]' ($w * $h)
  $bppDiv = [int]($bpp / 8)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = if ($originTop) { $fy } else { $h - 1 - $fy }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($fy * $w + $x) * $bppDiv
      $tb = [int]$b[$o]; $tg = [int]$b[$o + 1]; $tr = [int]$b[$o + 2]
      $ta = 255
      if ($hasA) { $ta = [int]$b[$o + 3] }
      $px[$ty * $w + $x] = ($ta -shl 24) -bor ($tr -shl 16) -bor ($tg -shl 8) -bor $tb
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

# ---------- write 32-bit TGA (standard bottom-up storage, descriptor 0x08) ----------
function WriteTga32([string]$path, [int]$w, [int]$h, [int[]]$pxTopDown) {
  $hdr = New-Object byte[] 18
  $hdr[0] = 0; $hdr[1] = 0; $hdr[2] = 2; $hdr[3] = 0; $hdr[4] = 0; $hdr[5] = 0
  $hdr[6] = 0; $hdr[7] = 0; $hdr[8] = 0
  $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte]($w -shr 8)
  $hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte]($h -shr 8)
  $hdr[16] = 32; $hdr[17] = 0x08
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write($hdr)
  # store bottom-up: file row 0 = image bottom row
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $a32 = $pxTopDown[$ty * $w + $x]
      $bw.Write([byte]($a32 -band 0xFF))           # B
      $bw.Write([byte](($a32 -shr 8) -band 0xFF))  # G
      $bw.Write([byte](($a32 -shr 16) -band 0xFF)) # R
      $bw.Write([byte](($a32 -shr 24) -band 0xFF)) # A
    }
  }
  $bw.Flush()
  $dir = Split-Path $path -Parent
  if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  [System.IO.File]::WriteAllBytes($path, $ms.ToArray())
  return $ms.Length
}

# ---------- recolor: vertical flag gradient (v=0 top -> blue, v=1 bottom -> yellow), luminance preserving ----------
# official Ukrainian: blue #0057B7, yellow #FFD700
function RecolorLivery([int]$argb, [double]$v) {
  $a = ($argb -shr 24) -band 0xFF
  if ($a -eq 0) { return $argb }
  $r = ($argb -shr 16) -band 0xFF; $g = ($argb -shr 8) -band 0xFF; $bl = $argb -band 0xFF
  $L = (0.299 * $r + 0.587 * $g + 0.114 * $bl) / 255.0
  $t = [Math]::Max(0.0, [Math]::Min(1.0, $v))
  $br = 0; $bg = 87; $bb = 183     # blue (top)
  $yr = 255; $yg = 215; $yb = 0    # yellow (bottom)
  $nr = [int](($br + ($yr - $br) * $t) * $L)
  $ng = [int](($bg + ($yg - $bg) * $t) * $L)
  $nb = [int](($bb + ($yb - $bb) * $t) * $L)
  if ($nr -gt 255) { $nr = 255 }; if ($ng -gt 255) { $ng = 255 }; if ($nb -gt 255) { $nb = 255 }
  return ($a -shl 24) -bor ($nr -shl 16) -bor ($ng -shl 8) -bor $nb
}

function RecolorArray([int[]]$px, [int]$w, [int]$h) {
  $out = New-Object 'int[]' $px.Count
  for ($y = 0; $y -lt $h; $y++) {
    $v = if ($h -gt 1) { [double]$y / ($h - 1) } else { 0 }
    $row = $y * $w
    for ($x = 0; $x -lt $w; $x++) { $out[$row + $x] = RecolorLivery $px[$row + $x] $v }
  }
  return $out
}

# ---------- flat ARGB image ----------
function NewFlat([int]$w, [int]$h, [int]$r, [int]$g, [int]$b, [int]$a = 255) {
  $c = ($a -shl 24) -bor ($r -shl 16) -bor ($g -shl 8) -bor $b
  $px = New-Object 'int[]' ($w * $h)
  for ($i = 0; $i -lt $px.Count; $i++) { $px[$i] = $c }
  return $px
}

# ---------- simplified Ukrainian trident (tryzub) ----------
# $alphaRef: optional mask (0..255 alpha per pixel) to clip the emblem; if null, opaque square
function DrawTrident([int]$w, [int]$h, [int[]]$alphaRef, [int]$emblemColor, [int]$fieldColor) {
  $add = New-Object System.Drawing.Bitmap($w, $h)
  $g = [System.Drawing.Graphics]::FromImage($add)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::FromArgb(255, ($fieldColor -shr 16) -band 0xFF, ($fieldColor -shr 8) -band 0xFF, $fieldColor -band 0xFF))
  $brush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, ($emblemColor -shr 16) -band 0xFF, ($emblemColor -shr 8) -band 0xFF, $emblemColor -band 0xFF))
  $u = [double]$w / 100.0
  $cx = 50.0 * $u
  # central spike
  $g.FillRectangle($brush, ($cx - 3.5 * $u), 26 * $u, 7 * $u, 56 * $u)
  $arrow = New-Object System.Drawing.Drawing2D.GraphicsPath
  $arrow.AddPolygon(@([System.Drawing.PointF]::new($cx - 9 * $u, 30 * $u), [System.Drawing.PointF]::new($cx, 4 * $u), [System.Drawing.PointF]::new($cx + 9 * $u, 30 * $u)))
  $g.FillPath($brush, $arrow)
  # side prong (left), mirrored for right
  $prong = New-Object System.Drawing.Drawing2D.GraphicsPath
  $prong.AddBezier([System.Drawing.PointF]::new(32 * $u, 40 * $u), [System.Drawing.PointF]::new(6 * $u, 26 * $u), [System.Drawing.PointF]::new(8 * $u, 60 * $u), [System.Drawing.PointF]::new(30 * $u, 72 * $u))
  $prong.AddBezier([System.Drawing.PointF]::new(30 * $u, 72 * $u), [System.Drawing.PointF]::new(14 * $u, 58 * $u), [System.Drawing.PointF]::new(14 * $u, 36 * $u), [System.Drawing.PointF]::new(32 * $u, 40 * $u))
  $g.FillPath($brush, $prong)
  $tip = New-Object System.Drawing.Drawing2D.GraphicsPath
  $tip.AddPolygon(@([System.Drawing.PointF]::new(20 * $u, 42 * $u), [System.Drawing.PointF]::new(11 * $u, 20 * $u), [System.Drawing.PointF]::new(36 * $u, 34 * $u)))
  $g.FillPath($brush, $tip)
  $g.TranslateTransform($w, 0); $g.ScaleTransform(-1, 1)
  $g.FillPath($brush, $prong)
  $g.FillPath($brush, $tip)
  $g.ResetTransform()
  # base crescent
  $penW = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, ($emblemColor -shr 16) -band 0xFF, ($emblemColor -shr 8) -band 0xFF, $emblemColor -band 0xFF), 6 * $u)
  $penW.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $penW.EndCap = [System.Drawing.Drawing2D.LineCap]::Round
  $base = New-Object System.Drawing.Drawing2D.GraphicsPath
  $base.AddArc(22 * $u, 56 * $u, 56 * $u, 34 * $u, 15, 150)
  $g.DrawPath($penW, $base)
  $g.Dispose()
  $out = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $a = 255
      if ($null -ne $alphaRef) { $a = ($alphaRef[$y * $w + $x] -shr 24) -band 0xFF }
      if ($a -gt 0) {
        $c = $add.GetPixel($x, $y)
        $out[$y * $w + $x] = ($a -shl 24) -bor (($c.R -band 0xFF) -shl 16) -bor (($c.G -band 0xFF) -shl 8) -bor ($c.B -band 0xFF)
      } else { $out[$y * $w + $x] = 0 }
    }
  }
  $add.Dispose()
  return $out
}
