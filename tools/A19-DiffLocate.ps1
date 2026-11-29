# A19-DiffLocate.ps1 - diff two capture frames and localise the change.
# Prints a 16px-cell ASCII change map (0-9 = fraction of differing pixels) restricted to the
# 3D viewport (default y 0..412), plus the bbox of cells above a threshold.
# This is how we find placed buildings / produced units without ever reading an image.
param(
  [Parameter(Mandatory=$true)][string]$A,
  [Parameter(Mandatory=$true)][string]$B,
  [int]$Cell = 16,
  [int]$YMax = 412,          # viewport height cut (control bar starts ~416)
  [int]$XMin = 0, [int]$XMax = 800,
  [int]$Thresh = 24          # per-pixel channel-sum difference that counts as "changed"
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
function Load([string]$p) {
  $i = [System.Drawing.Image]::FromFile($p); $b = New-Object System.Drawing.Bitmap($i); $i.Dispose(); return $b
}
$ba = Load $A; $bb = Load $B
if ($ba.Width -ne $bb.Width -or $ba.Height -ne $bb.Height) { Write-Host 'SIZE MISMATCH'; exit 1 }
$cols = [int][Math]::Ceiling($XMax / $Cell); $rows = [int][Math]::Ceiling($YMax / $Cell)
$cnt = New-Object 'int[]' ([int]($rows * $cols))
$changed = 0; $samples = 0
for ($y = 0; $y -lt $YMax; $y++) {
  for ($x = $XMin; $x -lt $XMax; $x++) {
    $p = $ba.GetPixel($x, $y); $q = $bb.GetPixel($x, $y)
    if (([Math]::Abs($p.R-$q.R) + [Math]::Abs($p.G-$q.G) + [Math]::Abs($p.B-$q.B)) -gt $Thresh) {
      $idx = [Math]::Floor($y / $Cell) * $cols + [Math]::Floor($x / $Cell)
      if ($idx -ge $cnt.Length) { throw ('index {0} out of range (len {1}) y={2} x={3} cols={4} rows={5}' -f $idx, $cnt.Length, $y, $x, $cols, $rows) }
      $cnt[$idx]++
      $changed++
    }
    $samples++
  }
}
$ba.Dispose(); $bb.Dispose()
$hdr = '     '
$hdr
for ($cx = 0; $cx -lt $cols; $cx++) { $hdr += $(if ($cx % 5 -eq 0) { [char](65 + ([int][Math]::Floor($cx / 5) % 26)) } else { ' ' }) }
$hdr
$hit = New-Object System.Collections.ArrayList
for ($cy = 0; $cy -lt $rows; $cy++) {
  $row = ''
  for ($cx = 0; $cx -lt $cols; $cx++) {
    $f = $cnt[$cy * $cols + $cx] / ($Cell * $Cell)
    $row += $(if ($f -eq 0) { '.' } else { [Math]::Min(9, [Math]::Ceiling($f * 9)) })
    if ($cnt[$cy * $cols + $cx] -gt ($Cell * $Cell * 0.15)) { [void]$hit.Add(@($cx, $cy)) }
  }
  '{0,4} {1}' -f ($cy * $Cell), $row
}
'total changed px: {0} of {1} ({2:N2}%)' -f $changed, $samples, (100.0 * $changed / $samples)
if ($hit.Count -gt 0) {
  $x0 = ($hit | ForEach-Object { $_[0] } | Measure-Object -Minimum).Minimum
  $x1 = ($hit | ForEach-Object { $_[0] } | Measure-Object -Maximum).Maximum
  $y0 = ($hit | ForEach-Object { $_[1] } | Measure-Object -Minimum).Minimum
  $y1 = ($hit | ForEach-Object { $_[1] } | Measure-Object -Maximum).Maximum
  'hot-cell bbox (x): {0}..{1}  (y): {2}..{3}  -> px x {4}..{5}  y {6}..{7}' -f $x0, $x1, $y0, $y1, ($x0 * $Cell), (($x1 + 1) * $Cell), ($y0 * $Cell), (($y1 + 1) * $Cell)
} else { 'no hot cells above 15% threshold' }
