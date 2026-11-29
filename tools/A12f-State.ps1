# A12f-State.ps1 - classify which SCREEN a capture shows, numerically. No image reads.
#
# The three states this project keeps confusing are:
#   lobby   - Skirmish lobby: dark, big static panels, ~1.7k colours, blackFrac ~28%
#   match   - live match: world terrain, ~2.4k+ colours, blackFrac <3%, animated
#   loading - white/blank transitional: very few colours, meanLum > 200
# A false "READY" from a colour threshold is what made earlier runs waste whole matches, so this
# tool prints the numbers AND the verdict with the discriminating evidence next to it.
param([Parameter(Mandatory=$true)][string]$Paths)   # comma-separated list
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($p in ($Paths -split ',')) {
  $p = $p.Trim()
  if (-not (Test-Path $p)) { Write-Host ("MISSING {0}" -f $p); continue }
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $p).Path)
  $b = New-Object System.Drawing.Bitmap($img); $img.Dispose()
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $black = 0; $n = 0; $lumSum = 0.0
  for ($y = 0; $y -lt $b.Height; $y += 3) {
    for ($x = 0; $x -lt $b.Width; $x += 3) {
      $q = $b.GetPixel($x, $y)
      [void]$set.Add($q.ToArgb())
      $l = 0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B
      $lumSum += $l
      if ($l -lt 20) { $black++ }
      $n++
    }
  }
  $cols = $set.Count; $bf = 100.0 * $black / $n; $ml = $lumSum / $n
  # the command bar is a near-black strip at the bottom; the world above it is colourful.
  # A live match has a dark bar AND a rich world. The lobby has neither.
  $barLum = 0.0; $bn = 0
  for ($y = [int]($b.Height * 0.86); $y -lt $b.Height; $y += 4) {
    for ($x = [int]($b.Width * 0.30); $x -lt [int]($b.Width * 0.70); $x += 6) {
      $q = $b.GetPixel($x, $y); $barLum += (0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B); $bn++
    }
  }
  if ($bn) { $barLum = $barLum / $bn }
  $worldCols = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = 0; $y -lt [int]($b.Height * 0.80); $y += 6) {
    for ($x = 0; $x -lt $b.Width; $x += 6) { [void]$worldCols.Add($b.GetPixel($x, $y).ToArgb()) }
  }
  $wc = $worldCols.Count
  $b.Dispose()
  $state = 'UNKNOWN'
  if ($ml -gt 180 -and $cols -lt 500) { $state = 'loading/blank' }
  elseif ($bf -lt 12 -and $ml -gt 45) { $state = 'MATCH' }          # live world: bright, few blacks
  elseif ($bf -gt 20) { $state = 'lobby/panel' }                     # dark static UI
  Write-Host ("{0,-32} cols={1,5} black={2,5:N1}% meanLum={3,5:N1} barLum={4,5:N1} worldCols={5,5}  -> {6}" -f `
    (Split-Path $p -Leaf), $cols, $bf, $ml, $barLum, $wc, $state)
}
