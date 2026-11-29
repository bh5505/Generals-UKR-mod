# R7-WalkList.ps1 - walk a scrollable combo to the end, grabbing each step, then stitch.
# Reuses the already-tested R7-UI (asserts foreground) and R7-Grab (diagnostic only).
# Output: mod\work\qa\scratch\walk-NN.DIAGNOSTIC.png  +  walk-strip.png (one row per step, stacked)
param(
  [int]$Steps = 34,
  [int]$ArrowX = 478,
  [int]$ArrowY = 216,
  [int]$ReopenX = 480,
  [int]$ReopenY = 124,
  [int]$CropX = 262,
  [int]$CropY = 116,
  [int]$CropW = 200,
  [int]$CropH = 112,
  [int]$RowH = 22,
  [switch]$NoReopen
)

$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
Set-Location $w
Add-Type -AssemblyName System.Drawing

if (-not $NoReopen) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File tools\R7-UI.ps1 -Click "$ReopenX,$ReopenY" | Out-Null
  Start-Sleep -Milliseconds 2200
}

$files = @()
for ($i = 0; $i -lt $Steps; $i++) {
  $name = ('walk-{0:D2}' -f $i)
  & powershell -NoProfile -ExecutionPolicy Bypass -File tools\R7-Grab.ps1 -Out $name | Out-Null
  $files += (Join-Path $w ("mod\work\qa\scratch\" + $name + '.DIAGNOSTIC.png'))
  $r = & powershell -NoProfile -ExecutionPolicy Bypass -File tools\R7-UI.ps1 -Click "$ArrowX,$ArrowY"
  if (($r | Out-String) -match 'REFUSED') { Write-Output ("STOP at step {0}: {1}" -f $i, ($r | Out-String).Trim()); break }
  Start-Sleep -Milliseconds 420
}

# stitch: one crop strip per step, stacked vertically
$out = Join-Path $w 'mod\work\qa\scratch\walk-strip.png'
$tileH = $CropH
$total = New-Object System.Drawing.Bitmap $CropW, ($tileH * $files.Count)
$g = [System.Drawing.Graphics]::FromImage($total)
$g.Clear([System.Drawing.Color]::Black)
$labels = New-Object System.Drawing.Font 'Consolas', 7
$brush = [System.Drawing.Brushes]::Yellow
for ($i = 0; $i -lt $files.Count; $i++) {
  $b = [System.Drawing.Bitmap]::FromFile($files[$i])
  $rect = New-Object System.Drawing.Rectangle $CropX, $CropY, $CropW, $CropH
  $c = $b.Clone($rect, $b.PixelFormat)
  $g.DrawImage($c, 0, ($i * $tileH))
  $g.DrawString(("$i"), $labels, $brush, 1, ($i * $tileH) + 1)
  $c.Dispose(); $b.Dispose()
}
$g.Dispose()
$total.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$total.Dispose()
Write-Output ("grabbed {0} steps -> {1}  ({2} bytes)" -f $files.Count, $out, (Get-Item $out).Length)
