. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$t = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'

function Analyze([string]$path, [int]$w, [int]$h, [int[]]$px) {
  $blue = 0; $yellow = 0; $other = 0; $trans = 0
  for ($y = 0; $y -lt $h; $y += 4) {
    for ($x = 0; $x -lt $w; $x += 4) {
      $c = $px[$y * $w + $x]
      $a = ($c -shr 24) -band 0xFF
      if ($a -eq 0) { $trans++; continue }
      $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
      # distance to official blue (0,87,183) and yellow (255,215,0)
      $db = [Math]::Sqrt(($r - 0) * ($r - 0) + ($g - 87) * ($g - 87) + ($b - 183) * ($b - 183))
      $dy = [Math]::Sqrt(($r - 255) * ($r - 255) + ($g - 215) * ($g - 215) + ($b - 0) * ($b - 0))
      if ($db -lt $dy) { $blue++ } else { $yellow++ }
    }
  }
  "  sampled=$($blue + $yellow + $trans) blue=$blue yellow=$yellow transparent=$trans"
  # corner + center colors
  "  topleft=0x{0:X8} center=0x{1:X8} botright=0x{2:X8}" -f $px[0], $px[[int]($h / 2) * $w + [int]($w / 2)], $px[($h - 1) * $w + $w - 1]
}

$e = ReadTga (Join-Path $t 'ukr_gstlth.tga')
"EMBLEM 64x64:"
Analyze 'x' $e.W $e.H $e.Px

$w2 = ReadTga (Join-Path $t 'ukr_utwall_d.tga')
"WALL 128x128:"
Analyze 'x' $w2.W $w2.H $w2.Px

# emblem coverage: count opaque pixels (the trident+field should fill the decal shape)
$op = 0; for ($i = 0; $i -lt $e.Px.Count; $i++) { if ((($e.Px[$i] -shr 24) -band 0xFF) -gt 0) { $op++ } }
"emblem opaque px: $op / $($e.Px.Count)"
