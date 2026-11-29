# A19-Subject.ps1 - numeric subject analysis for A-19 captures. NEVER displays or loads images
# into an agent context beyond numbers. Reports, per PNG: the bbox/centroid/pixel-count of
# strongly-blue and strongly-yellow subject pixels in the world view (y<470, x<740), plus
# mean RGB of those pixels. Multiple paths print one line each.
param([string]$Paths = '', [string]$ListFile = '')
if ($ListFile) { $Paths = @(Get-Content $ListFile | Where-Object { $_.Trim() -and -not $_.Trim().StartsWith('#') }) }
else { $Paths = @($Paths -split ',' | ForEach-Object { $_.Trim() }) }
foreach ($p in $Paths) {
  if (-not (Test-Path $p)) { Write-Output ("MISSING " + $p); continue }
  Add-Type -AssemblyName System.Drawing
  $img = [System.Drawing.Image]::FromFile($p)
  $bmp = New-Object System.Drawing.Bitmap($img)
  $img.Dispose()
  $W = $bmp.Width; $H = $bmp.Height
  $maxY = [int]($H * 0.82); $maxX = $W - 2
  $br=0;$bg=0;$bb=0;$bn=0; $yr=0;$yg=0;$yb=0;$yn=0
  $bminx=9999;$bmaxx=-1;$bminy=9999;$bmaxy=-1; $yminx=9999;$ymaxx=-1;$yminy=9999;$ymaxy=-1
  $lum=0.0; $sat=0.0; $n=0
  for ($y = 0; $y -lt $maxY; $y += 2) {
    for ($x = 0; $x -lt $maxX; $x += 2) {
      $q = $bmp.GetPixel($x, $y)
      $l = 0.299*$q.R + 0.587*$q.G + 0.114*$q.B
      $mx = [Math]::Max($q.R, [Math]::Max($q.G, $q.B)); $mn = [Math]::Min($q.R, [Math]::Min($q.G, $q.B))
      $s = if ($mx) { ($mx - $mn) / $mx } else { 0 }
      $lum += $l; $sat += $s; $n++
      if ($q.B -gt 90 -and $q.B -gt $q.R + 40 -and $q.B -gt $q.G + 20) {
        $br+=$q.R;$bg+=$q.G;$bb+=$q.B;$bn++
        if ($x -lt $bminx){$bminx=$x}; if ($x -gt $bmaxx){$bmaxx=$x}
        if ($y -lt $bminy){$bminy=$y}; if ($y -gt $bmaxy){$bmaxy=$y}
      }
      if ($q.R -gt 140 -and $q.G -gt 110 -and $q.B -lt 90 -and $q.R -gt $q.B + 80) {
        $yr+=$q.R;$yg+=$q.G;$yb+=$q.B;$yn++
        if ($x -lt $yminx){$yminx=$x}; if ($x -gt $ymaxx){$ymaxx=$x}
        if ($y -lt $yminy){$yminy=$y}; if ($y -gt $ymaxy){$ymaxy=$y}
      }
    }
  }
  $bmp.Dispose()
  $bl = if ($bn) { ('blue n={0} rgb=({1},{2},{3}) bbox=({4},{5})-({6},{7}) size={8}x{9} centre=({10},{11})' -f $bn,[int]($br/$bn),[int]($bg/$bn),[int]($bb/$bn),$bminx,$bminy,$bmaxx,$bmaxy,($bmaxx-$bminx+1),($bmaxy-$bminy+1),[int](($bminx+$bmaxx)/2),[int](($bminy+$bmaxy)/2)) } else { 'blue none' }
  $yl = if ($yn) { ('yell n={0} rgb=({1},{2},{3}) bbox=({4},{5})-({6},{7}) size={8}x{9} centre=({10},{11})' -f $yn,[int]($yr/$yn),[int]($yg/$yn),[int]($yb/$yn),$yminx,$yminy,$ymaxx,$ymaxy,($ymaxx-$yminx+1),($ymaxy-$yminy+1),[int](($yminx+$ymaxx)/2),[int](($yminy+$ymaxy)/2)) } else { 'yell none' }
  Write-Output ("{0}  [{1}x{2}]  frameLum={3} frameSat={4}" -f (Split-Path $p -Leaf), $W, $H, [int]($lum/$n), [Math]::Round($sat/$n,3))
  Write-Output ("    " + $bl)
  Write-Output ("    " + $yl)
}
