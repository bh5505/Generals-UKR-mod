$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$img = ReadTga "$w\mod\uk\Art\Textures\ukr_cb_logo.tga"
$W = $img.W; $H = $img.H; $px = $img.Px

# gold mask
$mask = New-Object 'bool[]' ($W * $H)
for ($i = 0; $i -lt $px.Length; $i++) {
  $p = $px[$i]
  $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
  if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r - $b) -gt 60)) { $mask[$i] = $true }
}

# quadratic-ish fill: flood fill 4-connectivity to close the wreath gaps, then label
# First: label unclosed components
$lab = New-Object 'int[]' ($W * $H)
$n = 0
$comps = @()
for ($s = 0; $s -lt $mask.Length; $s++) {
  if (-not $mask[$s]) { continue }
  if ($lab[$s] -ne 0) { continue }
  $n++
  $q = New-Object System.Collections.Generic.Queue[int]
  $q.Enqueue($s); $lab[$s] = $n
  $cnt = 0; $x0 = $W; $x1 = -1; $y0 = $H; $y1 = -1
  while ($q.Count -gt 0) {
    $i = $q.Dequeue(); $cnt++
    $y = [int]($i / $W); $x = $i - $y * $W
    if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }
    if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y }
    if ($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0) { $lab[$i-1] = $n; $q.Enqueue($i-1) }
    if ($x -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0) { $lab[$i+1] = $n; $q.Enqueue($i+1) }
    if ($y -gt 0 -and $mask[$i-$W] -and $lab[$i-$W] -eq 0) { $lab[$i-$W] = $n; $q.Enqueue($i-$W) }
    if ($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0) { $lab[$i+$W] = $n; $q.Enqueue($i+$W) }
  }
  $comps += [PSCustomObject]@{ Id = $n; Px = $cnt; X0 = $x0; X1 = $x1; Y0 = $y0; Y1 = $y1 }
}
Write-Output "gold components: $n"
$comps | Sort-Object Px -Descending | Select-Object -First 12 | Format-Table -AutoSize

Write-Output "`n--- full-detail map of roundel bbox, 1 char = 2x2 px ---"
$step = 2
for ($y = 12; $y -lt 100; $y += $step) {
  $sb = New-Object System.Text.StringBuilder
  for ($x = 18; $x -lt 126; $x += $step) {
    $c = 0; $t = 0
    for ($yy = $y; $yy -lt [math]::Min($y+$step, $H); $yy++) {
      for ($xx = $x; $xx -lt [math]::Min($x+$step, $W); $xx++) {
        $t++
        if ($mask[$yy * $W + $xx]) { $c++ }
      }
    }
    $f = $c / [math]::Max(1,$t)
    $ch = if ($f -ge 0.9) { '#' } elseif ($f -ge 0.45) { '+' } elseif ($f -gt 0) { '.' } else { ' ' }
    [void]$sb.Append($ch)
  }
  Write-Output ("{0,4}|{1}" -f $y, $sb.ToString())
}
