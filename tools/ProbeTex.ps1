# ProbeTex.ps1 - print size + corner/center pixels of DDS (legacy layout) or TGA/PNG
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$ext = [System.IO.Path]::GetExtension($Path).ToLower()
if ($ext -eq '.dds') {
  $b = [System.IO.File]::ReadAllBytes($Path)
  # game legacy DDS: W at @16, H at @12 (verified vs game render via ReadDds)
  $w = [int]$b[16] + ([int]$b[17] -shl 8) + ([int]$b[18] -shl 16)
  $h = [int]$b[12] + ([int]$b[13] -shl 8) + ([int]$b[14] -shl 16)
  "DDS $w x $h  (4:3 ratio: {0:0.###})" -f ($w / $h)
} elseif ($ext -eq '.tga') {
  $r = ReadTga $Path
  "TGA $($r.W) x $($r.H)"
  $w = $r.W; $h = $r.H
  "tl=0x{0:X8} c=0x{1:X8} br=0x{2:X8}" -f $r.Px[0], $r.Px[([int]($w/2)) * $w + [int]($h/2)], $r.Px[$w * $h - 1]
} else {
  $bmp = [System.Drawing.Image]::FromFile($Path)
  "$ext $($bmp.Width) x $($bmp.Height)"
  $px = $bmp.GetPixel(0, 0)
  $cx = [int]($bmp.Width / 2); $cy = [int]($bmp.Height / 2)
  $pm = $bmp.GetPixel($cx, $cy)
  "tl=#{0:X2}{1:X2}{2:X2} a{3}  center=#{0:X2}{1:X2}{2:X2} a{3}" -f $px.R, $px.G, $px.B, $px.A, $pm.R, $pm.G, $pm.B, $pm.A
  # check if any transparent pixel
  $tr = 0; $total = 0
  $step = [Math]::Max(1, [int][Math]::Ceiling($bmp.Width / 64.0))
  for ($y = 0; $y -lt $bmp.Height; $y += $step) {
    for ($x = 0; $x -lt $bmp.Width; $x += $step) {
      $total++
      if ($bmp.GetPixel($x, $y).A -lt 250) { $tr++ }
    }
  }
  "transparent-ish samples: $tr / $total"
  $bmp.Dispose()
}
