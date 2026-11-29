# ART-FindPalette.ps1 - find pixels matching a reference RGB within a tolerance, cluster them.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Hex,   # e.g. DEAE26
  [int]$Tol = 26,
  [int]$MinPx = 6,
  [int]$YStart = 0, [int]$YEnd = 0
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$tr = [Convert]::ToInt32($Hex.Substring(0,2),16)
$tg = [Convert]::ToInt32($Hex.Substring(2,2),16)
$tb = [Convert]::ToInt32($Hex.Substring(4,2),16)
$bmp = [System.Drawing.Bitmap]::FromFile((Resolve-Path $File))
$W=$bmp.Width; $H=$bmp.Height
if ($YEnd -le 0) { $YEnd = $H }
$rect = New-Object System.Drawing.Rectangle 0,0,$W,$H
$data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$rb = $data.Stride
$buf = New-Object 'byte[]' ($rb*$H)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $buf, 0, $buf.Length)
$bmp.UnlockBits($data); $bmp.Dispose()
"$([System.IO.Path]::GetFileName($File)) ${W}x${H} rows $YStart..$YEnd  target #$Hex tol=$Tol"
$hit = New-Object 'bool[]' ($W*$H)
$n=0
for ($y=$YStart;$y -lt $YEnd;$y++){ for($x=0;$x -lt $W;$x++){
  $o=$y*$rb+$x*4
  $r=[int]$buf[$o+2]; $g=[int]$buf[$o+1]; $bl=[int]$buf[$o]
  if ([Math]::Abs($r-$tr) -le $Tol -and [Math]::Abs($g-$tg) -le $Tol -and [Math]::Abs($bl-$tb) -le $Tol) { $hit[$y*$W+$x]=$true; $n++ }
}}
"  matched $n px"
$lab = New-Object 'int[]' ($W*$H); $comps=@()
for ($s=0;$s -lt $hit.Length;$s++){
  if (-not $hit[$s] -or $lab[$s] -ne 0) { continue }
  $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($s); $lab[$s]=1
  $c=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while ($q.Count -gt 0) {
    $i=$q.Dequeue(); $c++; $yy=[int][math]::Floor($i/$W); $xx=$i-$yy*$W
    if($xx -lt $x0){$x0=$xx}; if($xx -gt $x1){$x1=$xx}; if($yy -lt $y0){$y0=$yy}; if($yy -gt $y1){$y1=$yy}
    if($xx -gt 0    -and $hit[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=1; $q.Enqueue($i-1)}
    if($xx -lt $W-1 -and $hit[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=1; $q.Enqueue($i+1)}
    if($yy -gt 0    -and $hit[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=1; $q.Enqueue($i-$W)}
    if($yy -lt $H-1 -and $hit[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=1; $q.Enqueue($i+$W)}
  }
  if ($c -ge $MinPx) { $comps += [PSCustomObject]@{Px=$c;X0=$x0;X1=$x1;Y0=$y0;Y1=$y1;RW=($x1-$x0+1);RH=($y1-$y0+1)} }
}
"  clusters >= $MinPx px: $($comps.Count)"
$comps | Sort-Object Px -Descending | Select-Object -First 14 | ForEach-Object {
  "    px={0,5} bbox=({1},{2})..({3},{4})  {5}x{6}" -f $_.Px,$_.X0,$_.Y0,$_.X1,$_.Y1,$_.RW,$_.RH
}
