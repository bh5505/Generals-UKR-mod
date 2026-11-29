# AD-emblem-build2.ps1 -- two emblem variants, measured.
#  A: square crop, uniform scale  -> emblem stays an ELLIPSE (faithful but squashed disc)
#  B: ellipse bbox, anisotropic   -> emblem becomes a true CIRCLE, fills the frame
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing

$src = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ukr_cb_logo.tga'
$img = ReadTga $src
$w = $img.W; $h = $img.H; $px = $img.Px
$dst = 48

function IsInk([int]$v) {
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
  return ((($mx - $mn) -gt 40) -or ($mx -gt 110))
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
"Src ink bbox x=$mnx..$mxx (w=$($mxx-$mnx+1))  y=$mny..$mxy (h=$($mxy-$mny+1))"

function Sample([int]$x0, [int]$y0, [double]$sw, [double]$sh, [int]$pad) {
  # $pad = source px of dark margin added around the artwork on all sides
  $out = New-Object 'int[]' ($dst * $dst)
  $bx = $sw / ($dst - 2 * $pad)
  $by = $sh / ($dst - 2 * $pad)
  for ($dy = 0; $dy -lt $dst; $dy++) {
    for ($dx = 0; $dx -lt $dst; $dx++) {
      if (($dx -lt $pad) -or ($dx -ge ($dst - $pad)) -or ($dy -lt $pad) -or ($dy -ge ($dst - $pad))) {
        $out[$dy * $dst + $dx] = (255 -shl 24)   # black margin
        continue
      }
      $ix = $dx - $pad; $iy = $dy - $pad
      $inner = $dst - 2 * $pad
      $sx0 = $x0 + [int][Math]::Floor($ix * $bx); $sx1 = $x0 + [int][Math]::Floor(($ix + 1) * $bx)
      $sy0 = $y0 + [int][Math]::Floor($iy * $by); $sy1 = $y0 + [int][Math]::Floor(($iy + 1) * $by)
      if ($sx1 -le $sx0) { $sx1 = $sx0 + 1 }
      if ($sy1 -le $sy0) { $sy1 = $sy0 + 1 }
      if ($sx1 -gt $w) { $sx1 = $w }; if ($sy1 -gt $h) { $sy1 = $h }
      $sr = 0.0; $sg = 0.0; $sb = 0.0; $n = 0
      for ($y = $sy0; $y -lt $sy1; $y++) {
        $row = $y * $w
        for ($x = $sx0; $x -lt $sx1; $x++) {
          $v = $px[$row + $x]
          $sb += ($v -band 0xFF); $sg += (($v -shr 8) -band 0xFF); $sr += (($v -shr 16) -band 0xFF); $n++
        }
      }
      $ar = [int][Math]::Round($sr / $n); $ag = [int][Math]::Round($sg / $n); $ab = [int][Math]::Round($sb / $n)
      $out[$dy * $dst + $dx] = (255 -shl 24) -bor ($ar -shl 16) -bor ($ag -shl 8) -bor $ab
    }
  }
  return , $out
}

function ReportPack([int[]]$o, [string]$tag) {
  $colours = New-Object 'System.Collections.Generic.HashSet[int]'
  $gold = 0; $navy = 0; $dark = 0; $az = 0
  for ($i = 0; $i -lt $o.Length; $i++) {
    $v = $o[$i]; $null = $colours.Add($v)
    if (((($v -shr 24) -band 0xFF)) -eq 0) { $az++ }
    $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
    if (($r -gt 140) -and ($g -gt 100) -and ($b -lt 110) -and ($r -gt ($b + 60))) { $gold++ }
    elseif (($b -gt 70) -and ($b -gt ($r + 30))) { $navy++ }
    else { $dark++ }
  }
  $tot = $o.Length
  "  [$tag] colours=$($colours.Count) alphaZero=$az  gold=$([math]::Round(100*$gold/$tot,1))% navy=$([math]::Round(100*$navy/$tot,1))% dark=$([math]::Round(100*$dark/$tot,1))%"
}

# --- Variant A: uniform square crop (original artefact, disc stays elliptical) ---
$side = [Math]::Max($mxx - $mnx + 1, $mxy - $mny + 1) + 6
$ax = [int][Math]::Round((($mnx + $mxx) / 2.0) - $side / 2.0)
$ay = [int][Math]::Round((($mny + $mxy) / 2.0) - $side / 2.0)
if ($ax -lt 0) { $ax = 0 }; if ($ay -lt 0) { $ay = 0 }
$A = Sample $ax $ay $side $side 1

# --- Variant B: un-squash the ellipse into a true circle ---
# source window = the ink bbox exactly; aniso scale maps 97x78 -> (48-2)x(48-2)
$ex = $mnx; $ey = $mny
$B = Sample $ex $ey ($mxx - $mnx + 1) ($mxy - $mny + 1) 1

"Variant A (uniform, disc stays 1.24:1 ellipse):"
ReportPack $A 'A'
"Variant B (anisatropic, true circle):"
ReportPack $B 'B'

foreach ($set in @(@('A', $A), @('B', $B))) {
  $tag = $set[0]; $o = $set[1]
  $tga = Join-Path $PSScriptRoot ("UkrFactionEmblem48-$tag.tga")
  WriteTga32 $tga $dst $dst $o
  $png = Join-Path $PSScriptRoot ("UkrFactionEmblem48-$tag.png")
  $bmp = New-Object System.Drawing.Bitmap($dst, $dst)
  for ($y = 0; $y -lt $dst; $y++) {
    for ($x = 0; $x -lt $dst; $x++) {
      $v = $o[$y * $dst + $x]
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
    }
  }
  $bmp.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
  "  wrote $tga + $png"
}

""
"Variant B MappedImage (Coords = the ink bbox + 0 margin, Status NONE):"
@"
MappedImage UkrFactionEmblem
  Texture = ukr_cb_logo.tga
  TextureWidth = 256
  TextureHeight = 128
  Coords = Left:$mnx Top:$mny Right:$($mxx + 1) Bottom:$($mxy + 1)
  Status = NONE
End
"@

