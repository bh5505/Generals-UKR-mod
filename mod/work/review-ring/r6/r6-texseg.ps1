# r6-texseg.ps1 - subject segmentation by local texture energy; prints the mask as ASCII.
param([Parameter(Mandatory=$true)][string]$Path, [int]$N = 30)
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
if (-not ('R6Tex.T' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Tex.cs'))) -ReferencedAssemblies @('System','System.Core') -Language CSharp
}
$im = [R6Img.Img]::Load((Resolve-Path $Path).Path)
$lum = $im.LumArray()
$W = $im.W; $H = $im.H
$m = [R6Tex.T]::Subject($lum, $W, $H, 2, 2, 1.0)
$cnt = 0; foreach ($v in $m) { if ($v) { $cnt++ } }
# bbox
$minX=$W; $maxX=-1; $minY=$H; $maxY=-1
for ($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){ if($m[$y*$W+$x]){ if($x -lt $minX){$minX=$x}; if($x -gt $maxX){$maxX=$x}; if($y -lt $minY){$minY=$y}; if($y -gt $maxY){$maxY=$y} } } }
Write-Host ("FILE " + [IO.Path]::GetFileName($Path))
Write-Host ("MASK {0} px ({1:N3})  bbox {2}x{3} at {4},{5}  fill {6:N3}" -f $cnt, ($cnt/[double]($W*$H)), ($maxX-$minX+1), ($maxY-$minY+1), $minX, $minY, ($cnt/[double](($maxX-$minX+1)*($maxY-$minY+1))))
# print as a block map
$rows = $N
$cols = [int]($N * $W / $H)
for ($r = 0; $r -lt $rows; $r++) {
  $line = ''
  for ($c = 0; $c -lt $cols; $c++) {
    $x0 = [int]($c * $W / $cols); $x1 = [int](($c + 1) * $W / $cols)
    $y0 = [int]($r * $H / $rows); $y1 = [int](($r + 1) * $H / $rows)
    $cov = 0; $k = 0
    for ($y = $y0; $y -lt $y1; $y++) { for ($x = $x0; $x -lt $x1; $x++) { if ($m[$y*$W+$x]) { $cov++ }; $k++ } }
    $f = if ($k -gt 0) { $cov / [double]$k } else { 0 }
    if ($f -gt 0.85) { $line += '@' } elseif ($f -gt 0.6) { $line += '#' } elseif ($f -gt 0.35) { $line += '+' } elseif ($f -gt 0.12) { $line += '-' } elseif ($f -gt 0.02) { $line += '.' } else { $line += ' ' }
  }
  Write-Host $line
}
