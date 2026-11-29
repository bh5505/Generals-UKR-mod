# A19-Rect.ps1 - local subject rect finder. Given a capture, an approximate centre (phys px)
# and a search window, finds the bbox of subject-coloured pixels (blue / yellow / red / any)
# inside the window and prints a padded rect ready for the pack manifest.
# Modes: blue | yell | red | all
param(
  [string]$Path,
  [int]$Cx,
  [int]$Cy,
  [int]$Win = 260,
  [string]$Mode = 'all',
  [int]$Pad = 24
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Image]::FromFile((Resolve-Path $Path))
$bmp = New-Object System.Drawing.Bitmap($img); $img.Dispose()
$W = $bmp.Width; $H = $bmp.Height
$x0 = [Math]::Max(1, $Cx - $Win); $x1 = [Math]::Min($W - 2, $Cx + $Win)
$y0 = [Math]::Max([int]($H * 0.06), $Cy - $Win); $y1 = [Math]::Min([int]($H * 0.80), $Cy + $Win)
$minx=9999;$maxx=-1;$miny=9999;$maxy=-1;$n=0;$sr=0;$sg=0;$sb=0
for ($y = $y0; $y -le $y1; $y++) {
  for ($x = $x0; $x -le $x1; $x++) {
    $q = $bmp.GetPixel($x, $y)
    $hit = $false
    if ($Mode -eq 'blue' -or $Mode -eq 'all') {
      if ($q.B -gt 90 -and $q.B -gt $q.R + 40 -and $q.B -gt $q.G + 20) { $hit = $true }
    }
    if (-not $hit -and ($Mode -eq 'yell' -or $Mode -eq 'all')) {
      if ($q.R -gt 140 -and $q.G -gt 110 -and $q.B -lt 90 -and $q.R -gt $q.B + 80) { $hit = $true }
    }
    if (-not $hit -and ($Mode -eq 'red' -or $Mode -eq 'all')) {
      if ($q.R -gt 110 -and $q.R -gt $q.B + 50 -and $q.R -gt $q.G + 30) { $hit = $true }
    }
    if (-not $hit -and ($Mode -eq 'red2')) {
      # strict uniform red: the faction infantry uniforms read (151,33,19); the terrain's
      # dirt paths read (135,99,59) - the G channel separates them.
      if ($q.R -gt 115 -and $q.G -lt 75 -and $q.B -lt 70 -and $q.R -gt $q.G + 60) { $hit = $true }
    }
    if ($hit) {
      $n++; $sr+=$q.R; $sg+=$q.G; $sb+=$q.B
      if ($x -lt $minx){$minx=$x}; if ($x -gt $maxx){$maxx=$x}
      if ($y -lt $miny){$miny=$y}; if ($y -gt $maxy){$maxy=$y}
    }
  }
}
$bmp.Dispose()
if ($n -eq 0) { Write-Output "NOSUBJECT in window"; exit 1 }
$padL = [Math]::Max(0, $minx - $Pad); $padT = [Math]::Max(0, $miny - $Pad)
$padR = [Math]::Min($W - 1, $maxx + $Pad); $padB = [Math]::Min($H - 1, $maxy + $Pad)
Write-Output ("{0}`t{1}`t{2},{3},{4},{5}`tn={6} meanrgb=({7},{8},{9}) bbox=({10},{11})-({12},{13})" -f (Split-Path $Path -Leaf), $Mode, $padL, $padT, ($padR - $padL + 1), ($padB - $padT + 1), $n, [int]($sr/$n), [int]($sg/$n), [int]($sb/$n), $minx, $miny, $maxx, $maxy)
