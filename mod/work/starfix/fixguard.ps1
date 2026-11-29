$ErrorActionPreference = 'Stop'
$path   = 'C:\Users\libby\Default Project\tools\CheckForbiddenSymbols.ps1'
$tplPath= 'C:\Users\libby\Default Project\mod\work\starfix\(unused)'
$txt = [System.IO.File]::ReadAllText($path)

# Replace LabelGold + StarScore + CheckOne with an O(pixels) implementation:
# one pass collects every component's pixel list, bbox and centroid; then only
# components big enough to be a device are scored. The old version re-scanned the
# whole image once per component id, which is O(components x pixels) and hung on
# the 1024x1024 sprite sheets (hundreds of components).
$start = $txt.IndexOf('# Star-likeness of one gold component')
$end   = $txt.IndexOf('# ------------------------------------------------------------------ self test')
if ($start -lt 0 -or $end -lt 0) { throw 'markers not found' }

$new = @'
# Score ONE component (given its pixel list / bbox / centroid) for star-likeness.
# Returns a judgement or $null when the component cannot be a device.
function StarScoreComp($comp, $W, $H, $id) {
  $n = $comp.Px
  if ($n -lt 40) { return $null }
  $rw = $comp.X1 - $comp.X0 + 1
  $rh = $comp.Y1 - $comp.Y0 + 1
  $fill = $n / [double]($rw * $rh)
  if ($fill -lt 0.18 -or $rw -lt 12 -or $rh -lt 12) { return $null }
  $aspect = $rw / [double]$rh
  if ($aspect -lt 0.42 -or $aspect -gt 2.4) { return $null }
  $cx = $comp.SX / $n; $cy = $comp.SY / $n

  $maxR = [int][Math]::Ceiling([Math]::Sqrt($rw*$rw + $rh*$rh)) + 2
  $NG = 72
  $rad = New-Object 'int[]' $NG
  for ($k = 0; $k -lt $NG; $k++) {
    $th = ($k * (360.0/$NG)) * [Math]::PI / 180.0
    $hit = 0
    for ($r = $maxR; $r -ge 1; $r--) {
      $x = [int][Math]::Round($cx + $r*[Math]::Sin($th))
      $y = [int][Math]::Round($cy - $r*[Math]::Cos($th))
      if ($x -lt 0 -or $x -ge $W -or $y -lt 0 -or $y -ge $H) { continue }
      if ($comp.Lab[$y*$W+$x] -eq $id) { $hit = $r; break }
    }
    $rad[$k] = $hit
  }
  $mx = ($rad | Measure-Object -Maximum).Maximum
  $mn = ($rad | Measure-Object -Minimum).Minimum
  if ($mn -le 0) { return $null }
  $ratio = $mx / [double]$mn
  $thresh = $mn + 0.5 * ($mx - $mn)
  $peaks = 0
  for ($k = 0; $k -lt $NG; $k++) {
    $pm = $rad[($k - 1 + $NG) % $NG]; $cm = $rad[$k]; $nm = $rad[($k + 1) % $NG]
    if ($cm -ge $pm -and $cm -gt $nm -and $cm -gt $thresh) { $peaks++ }
  }
  return @{ Ratio=$ratio; Peaks=$peaks; W=$rw; H=$rh; Px=$n; CX=$cx; CY=$cy }
}

# Label the gold mask ONCE, collecting per-component stats in a single pass.
function LabelGold($img) {
  $W = $img.W; $H = $img.H; $px = $img.Px
  $mask = New-Object 'bool[]' ($W*$H)
  for ($i = 0; $i -lt $px.Length; $i++) { $mask[$i] = IsGoldPx $px[$i] }
  $lab = New-Object 'int[]' ($W*$H)
  $stats = @{}
  $nc = 0
  $q = New-Object System.Collections.Generic.Queue[int]
  for ($s = 0; $s -lt $mask.Length; $s++) {
    if (-not $mask[$s] -or $lab[$s] -ne 0) { continue }
    $nc++
    $q.Clear(); $q.Enqueue($s); $lab[$s] = $nc
    $cnt=0; $sx=0.0; $sy=0.0; $x0=$W; $x1=-1; $y0=$H; $y1=-1
    while ($q.Count -gt 0) {
      $i = $q.Dequeue(); $cnt++
      $y = [int][Math]::Floor($i / $W); $x = $i - $y*$W
      $sx += $x; $sy += $y
      if ($x -lt $x0) { $x0=$x }; if ($x -gt $x1) { $x1=$x }
      if ($y -lt $y0) { $y0=$y }; if ($y -gt $y1) { $y1=$y }
      if ($x -gt 0      -and $mask[$i-1]    -and $lab[$i-1]    -eq 0) { $lab[$i-1]=$nc;    $q.Enqueue($i-1) }
      if ($x -lt $W-1   -and $mask[$i+1]    -and $lab[$i+1]    -eq 0) { $lab[$i+1]=$nc;    $q.Enqueue($i+1) }
      if ($y -gt 0      -and $mask[$i-$W]   -and $lab[$i-$W]   -eq 0) { $lab[$i-$W]=$nc;   $q.Enqueue($i-$W) }
      if ($y -lt $H-1   -and $mask[$i+$W]   -and $lab[$i+$W]   -eq 0) { $lab[$i+$W]=$nc;   $q.Enqueue($i+$W) }
    }
    $stats[$nc] = @{ Px=$cnt; SX=$sx; SY=$sy; X0=$x0; X1=$x1; Y0=$y0; Y1=$y1 }
  }
  return @{ Lab=$lab; Count=$nc; Stats=$stats }
}

function CheckOne([string]$file) {
  $img = ReadTga $file
  $lr = LabelGold $img
  $hits = @()
  foreach ($id in $lr.Stats.Keys) {
    $st = $lr.Stats[$id]
    $st.Lab = $lr.Lab
    $sc = StarScoreComp $st $img.W $img.H $id
    if (-not $sc) { continue }
    if ($sc.Peaks -eq $PeakCount -and $sc.Ratio -ge $RatioMin) { $hits += $sc }
  }
  return @{ File=$file; W=$img.W; H=$img.H; Hits=$hits }
}

'@

$txt = $txt.Substring(0, $start) + $new + $txt.Substring($end)
[System.IO.File]::WriteAllText($path, $txt, (New-Object System.Text.UTF8Encoding($false)))
Write-Output 'guard rewritten (O(pixels) labelling)'
