$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$img = ReadTga "$w\mod\uk\Art\Textures\ukr_ui_factionpage.tga"
$W = $img.W; $H = $img.H; $px = $img.Px
$mask = New-Object 'bool[]' ($W*$H)
for ($i=0;$i -lt $px.Length;$i++) {
  $p=$px[$i]; $r=($p -shr 16) -band 0xFF; $g=($p -shr 8) -band 0xFF; $b=$p -band 0xFF
  if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $mask[$i]=$true }
}
$lab = New-Object 'int[]' ($W*$H); $n=0
for ($s=0;$s -lt $mask.Length;$s++) {
  if (-not $mask[$s] -or $lab[$s] -ne 0) { continue }
  $n++
  $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=$n
  while ($q.Count -gt 0) {
    $i=$q.Dequeue(); $y=[int][math]::Floor($i/$W); $x=$i-$y*$W
    if($x -gt 0   -and $mask[$i-1]  -and $lab[$i-1]  -eq 0){$lab[$i-1]=$n;  $q.Enqueue($i-1)}
    if($x -lt $W-1 -and $mask[$i+1]  -and $lab[$i+1]  -eq 0){$lab[$i+1]=$n;  $q.Enqueue($i+1)}
    if($y -gt 0   -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$n; $q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$n; $q.Enqueue($i+$W)}
  }
}
$counts=@{}
for($i=0;$i -lt $lab.Length;$i++){ $k=$lab[$i]; if($k -ne 0){ if($counts.ContainsKey($k)){$counts[$k]++}else{$counts[$k]=1} } }
# centre device = component with bbox strictly inside the ring bbox (id 3, 15798 px)
$centreId = 3

Write-Output "--- CENTRE DEVICE of factionpage, 1 char = 6x6 px (bbox 252..546 x 185..398) ---"
$step = 6
for ($y = 182; $y -le 402; $y += $step) {
  $sb = New-Object System.Text.StringBuilder
  for ($x = 248; $x -le 550; $x += $step) {
    $c=0;$t=0
    for ($yy=$y;$yy -lt [math]::Min($y+$step,$H);$yy++){
      for ($xx=$x;$xx -lt [math]::Min($x+$step,$W);$xx++){ $t++; if($lab[$yy*$W+$xx] -eq $centreId){$c++} }
    }
    $f=$c/[math]::Max(1,$t)
    $ch = if($f -ge 0.85){'#'} elseif($f -ge 0.45){'+'} elseif($f -gt 0){'.'} else {' '}
    [void]$sb.Append($ch)
  }
  Write-Output ("{0,4}|{1}" -f $y, $sb.ToString())
}

Write-Output "`n--- distinct colours in the centre-device bbox (unquantised, top 12) ---"
$h2=@{}
for($y=185;$y -le 398;$y++){ for($x=252;$x -le 546;$x++){
  $p=$px[$y*$W+$x]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p -band 0xFF
  $k="{0},{1},{2}" -f $r,$g,$b
  if($h2.ContainsKey($k)){$h2[$k]++}else{$h2[$k]=1}
}}
$h2.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 12 | ForEach-Object { "{0,-16}{1,8}" -f $_.Key,$_.Value }
