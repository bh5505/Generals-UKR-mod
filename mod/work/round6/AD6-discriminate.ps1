# AD6-discriminate.ps1 - is the LIVE in-game 48x48 Zelensky the real photo or the generated face?
# Method: normalised correlation at 16x16 on contrast-stretched luminance fingerprints.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $i = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]$b[$i + 2], [int]$b[$i + 1], [int]$b[$i]))
    }
  }
  return $bmp
}
function LoadAny([string]$p) { if ($p -match '\.tga$') { return (ReadTgaTopDown $p) } else { return (New-Object System.Drawing.Bitmap($p)) } }
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }

# fingerprint: crop the given square region, resample to GxG mean luminance, then z-normalise
function Fp($bmp, [int]$x0, [int]$y0, [int]$size, [int]$g) {
  $v = New-Object 'double[]' ($g*$g)
  for ($gy=0; $gy -lt $g; $gy++) {
    for ($gx=0; $gx -lt $g; $gx++) {
      $ax=[int][Math]::Floor($x0 + $gx*$size/$g); $bx=[int][Math]::Floor($x0 + ($gx+1)*$size/$g)-1
      $ay=[int][Math]::Floor($y0 + $gy*$size/$g); $by=[int][Math]::Floor($y0 + ($gy+1)*$size/$g)-1
      if ($bx -lt $ax) { $bx = $ax }; if ($by -lt $ay) { $by = $ay }
      $s=0.0;$n=0
      for($y=$ay;$y -le $by;$y++){for($x=$ax;$x -le $bx;$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
      $v[$gy*$g+$gx] = $s/$n
    }
  }
  $mean = ($v | Measure-Object -Average).Average
  $var = 0.0; foreach ($t in $v) { $var += ($t-$mean)*($t-$mean) }
  $sd = [Math]::Sqrt($var / $v.Count)
  if ($sd -lt 1e-6) { $sd = 1e-6 }
  for ($i=0;$i -lt $v.Count;$i++) { $v[$i] = ($v[$i]-$mean)/$sd }
  return ,$v
}
function Corr($a, $b) {
  $s=0.0; for ($i=0;$i -lt $a.Count;$i++) { $s += $a[$i]*$b[$i] }
  return $s / $a.Count
}

$sets = @{}
# LIVE in-game 48x48: 64x64 canvas, art at 0,0..48,48
$b = LoadAny (Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga')
$sets['LIVE48-zel'] = Fp $b 0 0 48 16
$b.Dispose()
# candidate A: the real photo, cropped+downscaled to 192 then to 48 (exactly what MakePortrait does)
$real = LoadAny (Join-Path $root 'mod\work\portraits\prev_zel_192.png')
$sets['REAL-192'] = Fp $real 0 0 192 16
$real.Dispose()
# candidate B: the round-6 generated face
$gen = LoadAny (Join-Path $root 'mod\work\round6\out\zelenskyy.png')
$sets['GEN-192'] = Fp $gen 0 0 192 16
$gen.Dispose()
# controls: the other two generals (should be dissimilar to all)
$h = LoadAny (Join-Path $root 'mod\uk\Art\Textures\HromPortrait_192.tga')
$sets['HROM-192'] = Fp $h 0 0 192 16
$h.Dispose()

"normalised correlation, 16x16 luminance fingerprint (1.0 = identical structure)"
$names = @($sets.Keys)
foreach ($a in $names) {
  foreach ($c in $names) {
    if ($a -ge $c) { continue }
    $r = Corr $sets[$a] $sets[$c]
    "{0,-10} vs {1,-10} r={2,6:N3} {3}" -f $a, $c, $r, $(if ($r -gt 0.80) { '<-- SAME PICTURE' } elseif ($r -gt 0.55) { '<-- related' } else { '' })
  }
}
