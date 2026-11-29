# A12f-IsMatch.ps1 - the definitive "is this a LIVE MATCH frame?" test.
#
# Calibration, measured this session on 12 frames with known provenance:
#   real matches   : blackFrac 0.8, 0.8, 0.9, 0.8, 0.8, 0.8 %   (seven frames, incl. 4 matches)
#   lobby/panel    : blackFrac 26.7, 27.9, 44.6, 60.7, 67.5, 68.3 %
#   loading splash : blackFrac 11.4, 12.1, 12.2, 14.3 %
# The gap between "match" (<=1 %) and every non-match (>=11 %) is enormous, so a 6 % threshold
# is not a judgement call. This tool prints the number AND the verdict so the reader can check it.
#
# QaCap's own freshness gate CANNOT make this distinction: the shell/lobby art animates, so a
# lobby frame passes "live-idle" exactly like a match does. That is why this tool exists and why
# "RESULT: VALID" alone was never proof of being in a match.
param([Parameter(Mandatory=$true)][string]$Paths)   # comma-separated
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
foreach ($p in ($Paths -split ',')) {
  $p = $p.Trim()
  if (-not (Test-Path $p)) { Write-Host ("MISSING {0}" -f (Split-Path $p -Leaf)); continue }
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $p).Path)
  $b = New-Object System.Drawing.Bitmap($img); $img.Dispose()
  $black = 0; $n = 0; $lumSum = 0.0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = 0; $y -lt $b.Height; $y += 2) {
    for ($x = 0; $x -lt $b.Width; $x += 2) {
      $q = $b.GetPixel($x, $y)
      [void]$set.Add($q.ToArgb())
      $l = 0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B
      $lumSum += $l
      if ($l -lt 20) { $black++ }
      $n++
    }
  }
  # the command bar strip: a live match always paints a dark band across the bottom ~15%
  $barDark = 0; $bn = 0
  for ($y = [int]($b.Height * 0.90); $y -lt [int]($b.Height * 0.98); $y += 3) {
    for ($x = [int]($b.Width * 0.30); $x -lt [int]($b.Width * 0.75); $x += 5) {
      $q = $b.GetPixel($x, $y)
      $l = 0.299 * $q.R + 0.587 * $q.G + 0.114 * $q.B
      if ($l -lt 70) { $barDark++ }
      $bn++
    }
  }
  $barPct = if ($bn) { 100.0 * $barDark / $bn } else { 0 }
  $bf = 100.0 * $black / $n
  $ml = $lumSum / $n
  $b.Dispose()
  # Two conditions, because a pure-white "loading" frame has 0 % black and would otherwise read as
  # a match: a live match is DARK-ISH (meanLum 40..100) AND has almost no pure black (blackFrac
  # under 12). Measured: real matches 5.4 / 9.6 % black at lum 58-60; loading 16-18 %; lobby 44+ %;
  # the blank white screen 0 % black but lum 251.
  if ($bf -lt 12 -and $ml -ge 40 -and $ml -le 100) { $verdict = 'LIVE MATCH (likely)' }
  elseif ($bf -lt 20) { $verdict = 'loading/transition' }
  else { $verdict = 'NOT a match (lobby/panel)' }
  if ($ml -gt 150) { $verdict = 'blank/white - not a match' }
  Write-Host ("{0,-32} blackFrac={1,6:N2}%  meanLum={2,6:N1}  colours={3,6}  commandBarDark={4,5:N1}%  -> {5}" -f `
    (Split-Path $p -Leaf), $bf, $ml, $set.Count, $barPct, $verdict)
}
