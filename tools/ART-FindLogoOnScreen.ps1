# ART-FindLogoOnScreen.ps1 - locate the faction logo box in an 800x600 capture by colour.
# The roundel palette is unique in the Command Bar (dark olive field + blue + gold), so a
# bounded colour-class blob search gives the drawn box without guessing.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [int]$YStart = 380,
  [int]$XTol = 40
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $File))
$W=$bmp.Width; $H=$bmp.Height
$rect = New-Object System.Drawing.Rectangle 0,0,$W,$H
$data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$rowBytes = $data.Stride
$buf = New-Object 'byte[]' ($rowBytes*$H)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $buf.Length)
$bmp.UnlockBits($data); $bmp.Dispose()
"capture ${W}x${H}  scanning y>=$YStart"

function Px([int]$x,[int]$y) {
  $o = $y*$rowBytes + $x*4
  return @([int]$buf[$o+2],[int]$buf[$o+1],[int]$buf[$o])
}
# gold-ish: r high, g mid-high, b low  (the roundel's #DEAE26)
$gold = New-Object 'bool[]' ($W*$H)
for ($y=$YStart;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){
  $c = Px $x $y
  if (($c[0] -ge 170 -and $c[0] -le 240) -and ($c[1] -ge 130 -and $c[1] -le 200) -and ($c[2] -le 90)) { $gold[$y*$W+$x]=$true }
}}
# components
$lab = New-Object 'int[]' ($W*$H); $comps=@()
for ($s=0;$s -lt $gold.Length;$s++){
  if (-not $gold[$s] -or $lab[$s] -ne 0) { continue }
  $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=1
  $cnt=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while ($q.Count -gt 0) {
    $i=$q.Dequeue(); $cnt++; $yy=[int][math]::Floor($i/$W); $xx=$i-$yy*$W
    if($xx -lt $x0){$x0=$xx}; if($xx -gt $x1){$x1=$xx}; if($yy -lt $y0){$y0=$yy}; if($yy -gt $y1){$y1=$yy}
    if($xx -gt 0    -and $gold[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=1; $q.Enqueue($i-1)}
    if($xx -lt $W-1 -and $gold[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=1; $q.Enqueue($i+1)}
    if($yy -gt 0    -and $gold[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=1; $q.Enqueue($i-$W)}
    if($yy -lt $H-1 -and $gold[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=1; $q.Enqueue($i+$W)}
  }
  if ($cnt -ge 12) { $comps += [PSCustomObject]@{Px=$cnt;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)} }
}
"gold components >=12px: $($comps.Count)"
$comps | Sort-Object Px -Descending | Select-Object -First 12 | ForEach-Object {
  "  px={0,5} bbox=({1},{2})..({3},{4})  {5}x{6}" -f $_.Px,$_.X0,$_.Y0,$_.X1,$_.Y1,$_.RW,$_.RH
}
if ($comps.Count -gt 0) {
  $a = $comps | Sort-Object Px -Descending | Select-Object -First 1
  "BIGGEST gold blob: bbox ($($a.X0),$($a.Y0))..($($a.X1),$($a.Y1)) = $($a.RW)x$($a.RH) px, $($a.Px) gold px"
  # ring outer bbox is the whole roundel; report band context
  $cx = [int](($a.X0+$a.X1)/2); $cy = [int](($a.Y0+$a.Y1)/2)
  "centre ($cx,$cy)"
}
