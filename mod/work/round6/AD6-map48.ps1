# AD6-map48.ps1 - ASCII map of the LIVE 48x48 general portraits (48x48 region of 64x64 canvas)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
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
$root = 'C:\Users\libby\Default Project'
$ramp = ' .:-=+*#%@'
foreach ($n in 'ZelenskyPortrait_48','HromPortrait_48','MelnykPortrait_48') {
  $p = Join-Path $root ("mod\uk\Art\Textures\$n.tga")
  $bmp = ReadTgaTopDown $p
  "===== $n.tga (${($bmp.Width)}x$($bmp.Height)) - 48x48 art region, 1 char per pixel row-pair ====="
  for ($y = 0; $y -lt 48; $y += 2) {
    $line = ''
    for ($x = 0; $x -lt 48; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $L = 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B
      $idx = [int][Math]::Floor($L/255.0*($ramp.Length-1))
      if ($idx -lt 0) {$idx=0}; if ($idx -ge $ramp.Length) {$idx=$ramp.Length-1}
      $line += $ramp[$idx]
    }
    '{0,2} |{1}|' -f $y, $line
  }
  # unique colour count
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 48;$x++){ $c=$bmp.GetPixel($x,$y); [void]$set.Add(($c.R -shl 16) -bor ($c.G -shl 8) -bor $c.B) } }
  "  unique colours in 48x48 = $($set.Count)"
  $bmp.Dispose(); ''
}
