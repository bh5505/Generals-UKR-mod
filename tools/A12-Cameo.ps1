# A12-Cameo.ps1 - measure saturation of each build-button cell in the control bar, to prove or
# disprove "the icons are greyscale / untextured".
#
# A real coloured cameo has high saturation (the Ukrainian flag / unit art). A cameo whose TEXTURE
# failed to load renders as the engine's grey placeholder; a cameo pointing at a MONO mapped image
# renders grey. Both show up as saturation near zero.
#
# The button grid is 9 columns x 2 rows; cell geometry is derived from the control bar rectangle.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [double]$X0 = 0.2225, [double]$Y0 = 0.7975,
  [double]$CellW = 0.055, [double]$CellH = 0.0615,
  [int]$Cols = 9, [int]$Rows = 2,
  [double]$SatThreshold = 0.18
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
$W = $img.Width; $H = $img.Height
"file $(Split-Path $Path -Leaf) ${W}x${H}"
"cell grid: {0}x{1} starting ({2:N4},{3:N4})" -f $Cols, $Rows, $X0, $Y0
$coloured = 0; $grey = 0; $blank = 0
for ($r = 0; $r -lt $Rows; $r++) {
  $line = ''
  for ($c = 0; $c -lt $Cols; $c++) {
    $px0 = [int](($X0 + $c * $CellW) * $W)
    $px1 = [int](($X0 + ($c + 1) * $CellW) * $W) - 3   # inset to skip the bevel
    $py0 = [int](($Y0 + $r * $CellH) * $H)
    $py1 = [int](($Y0 + ($r + 1) * $CellH) * $H) - 3
    if ($px1 -le $px0 -or $py1 -le $py0) { $line += '  --  '; continue }
    $satSum = 0.0; $n = 0; $lumSum = 0.0
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($y = $py0; $y -lt $py1; $y += 2) {
      for ($x = $px0; $x -lt $px1; $x += 2) {
        $p = $img.GetPixel($x, $y)
        $mx = [Math]::Max($p.R, [Math]::Max($p.G, $p.B))
        $mn = [Math]::Min($p.R, [Math]::Min($p.G, $p.B))
        if ($mx -gt 18) { $satSum += (($mx - $mn) / [double]$mx) }
        $lumSum += (0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B)
        [void]$set.Add($p.ToArgb())
        $n++
      }
    }
    if ($n -eq 0) { $line += '  --  '; continue }
    $sat = $satSum / $n
    $lum = $lumSum / $n
    $tag = 'GREY'
    if ($set.Count -lt 25 -and $lum -lt 40) { $tag = 'BLANK'; $blank++ }
    elseif ($sat -ge $SatThreshold) { $tag = 'COLOUR'; $coloured++ }
    else { $grey++ }
    $line += (' {0,3}:{1,5:N2}/{2,4:N2}' -f $tag.Substring(0, $tag.Length), $sat, ($lum / 255))
  }
  "row $r  $line"
}
''
"SUMMARY: coloured=$coloured  greyscale=$grey  blank=$blank  of $($Cols*$Rows) cells"
if ($grey + $blank -gt 0) {
  "VERDICT: FAIL - $($grey + $blank) of $($Cols*$Rows) build buttons are NOT coloured art"
} else {
  'VERDICT: PASS - every measured cell carries coloured art'
}
$img.Dispose()
