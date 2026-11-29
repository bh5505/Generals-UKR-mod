# A19-BarGrid2.ps1 - fine 4px luminance+brightness map of a capture region.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$X0 = 0, [int]$Y0 = 540, [int]$X1 = 440, [int]$Y1 = 600, [int]$Step = 4
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$chars = ' .:-=+*#%@'
# header: x scale
$hdr = '    '
for ($x = $X0; $x -lt $X1; $x += $Step) { $hdr += $(if ($x % 40 -lt $Step) { '|' } else { ' ' }) }
$hdr
for ($y = $Y0; $y -lt $Y1; $y += $Step) {
  $row = ''
  for ($x = $X0; $x -lt $X1; $x += $Step) {
    $s = 0.0; $c = 0; $sat = 0
    for ($dy = 0; $dy -lt $Step -and ($y+$dy) -lt $Y1; $dy++) {
      for ($dx = 0; $dx -lt $Step -and ($x+$dx) -lt $X1; $dx++) {
        $p = $img.GetPixel($x+$dx, $y+$dy)
        $s += (0.299*$p.R + 0.587*$p.G + 0.114*$p.B); $c++
        $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B)); $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
        if ($mx -gt 40 -and ($mx - $mn) -gt 40) { $sat++ }
      }
    }
    $l = if ($c) { $s / $c } else { 0 }
    $idx = [Math]::Min(9, [int]($l / 25.6))
    $ch = $chars[$idx]
    if ($sat -gt ($c * 0.4)) { $ch = $ch.ToString().ToUpper() }
    if ($ch -eq ' ') { $ch = '.' }
    $row += $ch
  }
  '{0,3} {1}' -f $y, $row
}
$img.Dispose()
