$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$img = ReadTga "$w\mod\uk\Art\Textures\ukr_cb_logo.tga"
$W = $img.W; $H = $img.H; $px = $img.Px

$mask = New-Object 'bool[]' ($W * $H)
for ($i = 0; $i -lt $px.Length; $i++) {
  $p = $px[$i]
  $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
  if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r - $b) -gt 60)) { $mask[$i] = $true }
}

# label
$lab = New-Object 'int[]' ($W * $H); $n = 0
for ($s = 0; $s -lt $mask.Length; $s++) {
  if (-not $mask[$s] -or $lab[$s] -ne 0) { continue }
  $n++
  $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s] = $n
  while ($q.Count -gt 0) {
    $i = $q.Dequeue(); $y = [int]($i/$W); $x = $i - $y*$W
    if ($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0) { $lab[$i-1]=$n; $q.Enqueue($i-1) }
    if ($x -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0) { $lab[$i+1]=$n; $q.Enqueue($i+1) }
    if ($y -gt 0 -and $mask[$i-$W] -and $lab[$i-$W] -eq 0) { $lab[$i-$W]=$n; $q.Enqueue($i-$W) }
    if ($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0) { $lab[$i+$W]=$n; $q.Enqueue($i+$W) }
  }
}

# component 2 = the one whose bbox is NOT touching the ring: pick smaller
$counts = @{}
for ($i=0;$i -lt $lab.Length;$i++){ $k=$lab[$i]; if($k -ne 0){ if($counts.ContainsKey($k)){$counts[$k]++}else{$counts[$k]=1} } }
$centreId = ($counts.GetEnumerator() | Sort-Object Value | Select-Object -First 1).Key
Write-Output "centre component id = $centreId (px=$($counts[$centreId]))"

Write-Output "`n--- CENTRE DEVICE, 1 char = 1 px ---"
for ($y = 32; $y -le 76; $y++) {
  $sb = New-Object System.Text.StringBuilder
  for ($x = 40; $x -le 100; $x++) {
    if ($lab[$y*$W+$x] -eq $centreId) { [void]$sb.Append('#') } else { [void]$sb.Append('.') }
  }
  Write-Output ("{0,3}|{1}" -f $y, $sb.ToString())
}

# geometry tests for a 5-pointed star:
# star centroid should have 5-fold symmetry. Test: for the centre device, count boundary
# transitions around a circle at several radii, and look for 5 peaks.
Write-Output "`n--- radial gold-coverage profile from device centroid (5-degree steps) ---"
$cx = 70.0; $cy = 54.0
# refine centroid
$sx=0.0;$sy=0.0;$c=0
for ($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){ if($lab[$y*$W+$x] -eq $centreId){ $sx+=$x;$sy+=$y;$c++ } } }
$cx=$sx/$c; $cy=$sy/$c
Write-Output ("centroid = ({0:N2}, {1:N2}) over {2} px" -f $cx,$cy,$c)

for ($r = 6; $r -le 22; $r += 2) {
  $line = @()
  for ($deg = 0; $deg -lt 360; $deg += 5) {
    $rad = $deg * [math]::PI / 180.0
    $x = [int][math]::Round($cx + $r*[math]::Sin($rad))
    $y = [int][math]::Round($cy - $r*[math]::Cos($rad))
    if ($x -ge 0 -and $x -lt $W -and $y -ge 0 -and $y -lt $H -and $lab[$y*$W+$x] -eq $centreId) { $line += '#' } else { $line += '.' }
  }
  Write-Output ("r={0,-3} {1}" -f $r, ($line -join ''))
}
