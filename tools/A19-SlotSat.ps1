# A19-SlotSat.ps1 - mean saturation/lum of each command-bar slot cell at any resolution.
# Client coords: slot N -> col ceil(N/2), row odd=top(even y=516d)/even=bottom(567d), col x=248+55*((N-1)/2 floor)
param([Parameter(Mandatory=$true)][string]$Path)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$sc = $img.Width / 800.0
foreach ($slot in 1..14) {
  $col = [int][Math]::Floor(($slot - 1) / 2)
  $row = if ($slot % 2 -eq 1) { 0 } else { 1 }
  $dx = 248 + $col * 55
  $dy = if ($row -eq 0) { 516 } else { 567 }
  $cx = [int]($dx * $sc); $cy = [int]($dy * $sc)
  $w = [int](44 * $sc); $h = [int](34 * $sc)
  $sat = 0.0; $lum = 0.0; $n = 0
  for ($y = $cy; $y -lt $cy + $h; $y++) { for ($x = $cx; $x -lt $cx + $w; $x++) {
    if ($x -ge $img.Width -or $y -ge $img.Height) { continue }
    $p = $img.GetPixel($x, $y)
    $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
    $sat += if ($mx -gt 0) { ($mx - $mn) / $mx } else { 0 }
    $lum += (0.299*$p.R + 0.587*$p.G + 0.114*$p.B); $n++
  } }
  if ($n -eq 0) { continue }
  'slot {0,2} ({1},{2}) sat={3,6:P1} lum={4,6:N1}' -f $slot, $dx, $dy, ($sat / $n), ($lum / $n)
}
$img.Dispose()
