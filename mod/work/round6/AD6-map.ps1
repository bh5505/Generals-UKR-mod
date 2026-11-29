# AD6-map.ps1 - ASCII luminance map of a TGA/PNG so I never read pixels into context
param([string]$Path, [int]$Grid = 32)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function LoadTgaTopDown([string]$p) {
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

$full = Join-Path 'C:\Users\libby\Default Project' $Path
if ($Path -match '\.tga$') { $bmp = LoadTgaTopDown $full } else { $bmp = New-Object System.Drawing.Bitmap($full) }
$w = $bmp.Width; $h = $bmp.Height
"== $Path  ${w}x${h}  grid ${Grid}x${Grid} =="
$ramp = ' .:-=+*#%@'
$cw = [double]$w / $Grid
$ch = [double]$h / $Grid
for ($gy = 0; $gy -lt $Grid; $gy++) {
  $line = ''
  for ($gx = 0; $gx -lt $Grid; $gx++) {
    $x0 = [int]($gx * $cw); $x1 = [int](($gx + 1) * $cw) - 1
    $y0 = [int]($gy * $ch); $y1 = [int](($gy + 1) * $ch) - 1
    if ($x1 -lt $x0) { $x1 = $x0 }
    if ($y1 -lt $y0) { $y1 = $y0 }
    $s = 0.0; $n = 0
    for ($y = $y0; $y -le $y1; $y++) {
      for ($x = $x0; $x -le $x1; $x++) {
        $c = $bmp.GetPixel($x, $y)
        $s += 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B; $n++
      }
    }
    $L = $s / $n
    $idx = [int][Math]::Floor($L / 255.0 * ($ramp.Length - 1))
    if ($idx -lt 0) { $idx = 0 }
    if ($idx -ge $ramp.Length) { $idx = $ramp.Length - 1 }
    $line += $ramp[$idx]
  }
  '{0,3} |{1}|' -f $gy, $line
}
$bmp.Dispose()
