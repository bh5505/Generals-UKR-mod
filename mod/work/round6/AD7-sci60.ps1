# AD7-sci60.ps1 - the actual test: every icon at its true 60x48, 1:1 and at 4x nearest.
# This is what the player sees in the build/research panel. If nine of these look alike,
# the set fails regardless of what any metric says.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$src = Join-Path $root 'mod\work\round6\sci\src'
$cw = 60; $ch = 48

$names = @(
  @('sci-fpv','FPV'), @('sci-salvage','salvage'), @('sci-fibre','fibre'),
  @('sci-ammo','ammo'), @('sci-armour','armour'), @('sci-counterbattery','counterbat'),
  @('sci-repair','repair'), @('sci-mig','MiG'), @('sci-recon','recon')
)

# box-filter downscale to 60x48, the same resampler the installer uses
function To60($p){
  $bmp=New-Object System.Drawing.Bitmap($p)
  $sw=$bmp.Width; $sh=$bmp.Height
  $o=New-Object System.Drawing.Bitmap($cw,$ch)
  for($y=0;$y -lt $ch;$y++){
    $ya=[int][Math]::Floor($y*$sh/$ch); $yb=[int][Math]::Floor(($y+1)*$sh/$ch)
    if($yb -le $ya){ $yb=$ya+1 }
    for($x=0;$x -lt $cw;$x++){
      $xa=[int][Math]::Floor($x*$sw/$cw); $xb=[int][Math]::Floor(($x+1)*$sw/$cw)
      if($xb -le $xa){ $xb=$xa+1 }
      $sr=0.0;$sg=0.0;$sb=0.0;$n=0
      for($yy=$ya;$yy -lt $yb;$yy++){
        for($xx=$xa;$xx -lt $xb;$xx++){
          $c=$bmp.GetPixel($xx,$yy)
          $sr+=$c.R;$sg+=$c.G;$sb+=$c.B;$n++ } }
      $r=[int][Math]::Round($sr/$n); $g=[int][Math]::Round($sg/$n); $b=[int][Math]::Round($sb/$n)
      $o.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$r,$g,$b))
    }
  }
  $bmp.Dispose()
  return $o
}

# montage A: 1:1 at 60x48, 3x3 grid with labels
$cols=3; $rows=3
$labH=11; $gap=8
$W=$cols*($cw+$gap)+$gap
$H=$rows*($ch+$labH+$gap)+$gap
$A=New-Object System.Drawing.Bitmap($W,$H)
$ga=[System.Drawing.Graphics]::FromImage($A)
$ga.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$ga.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$font=New-Object System.Drawing.Font('Consolas',7)
$brush=[System.Drawing.Brushes]::Gainsboro
$k=0
$cells=@()
foreach($n in $names){
  $c = To60 (Join-Path $src ($n[0] + '.jpg'))
  $cells += ,$c
  $cx = $gap + ($k % $cols)*($cw+$gap)
  $cy = $gap + [int][Math]::Floor($k / $cols)*($ch+$labH+$gap)
  $rect=New-Object System.Drawing.Rectangle(0,0,$cw,$ch)
  $dst=New-Object System.Drawing.Rectangle($cx,($cy+$labH),$cw,$ch)
  $ga.DrawImage($c,$dst,$rect,[System.Drawing.GraphicsUnit]::Pixel)
  $ga.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($cy+$labH-1),($cw+1),($ch+1))
  $ga.DrawString($n[1],$font,$brush,$cx,($cy+1))
  $k++
}
$ga.Dispose()
$pA=Join-Path $root 'mod\work\round6\MON6-SCI-60x48-NATIVE.png'
$A.Save($pA,[System.Drawing.Imaging.ImageFormat]::Png)
$A.Dispose()
"wrote $pA  ${W}x${H}   1:1 native cells"

# montage B: same nine at 4x nearest so structure is visible
$S=4
$W2=$cols*($cw*$S+$gap)+$gap
$H2=$rows*($ch*$S+$labH+$gap)+$gap
$B=New-Object System.Drawing.Bitmap($W2,$H2)
$gb=[System.Drawing.Graphics]::FromImage($B)
$gb.Clear([System.Drawing.Color]::FromArgb(255,26,26,28))
$gb.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gb.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$k=0
foreach($c in $cells){
  $cx = $gap + ($k % $cols)*($cw*$S+$gap)
  $cy = $gap + [int][Math]::Floor($k / $cols)*($ch*$S+$labH+$gap)
  $rect=New-Object System.Drawing.Rectangle(0,0,$cw,$ch)
  $dst=New-Object System.Drawing.Rectangle($cx,($cy+$labH),($cw*$S),($ch*$S))
  $gb.DrawImage($c,$dst,$rect,[System.Drawing.GraphicsUnit]::Pixel)
  $gb.DrawRectangle([System.Drawing.Pens]::DimGray,($cx-1),($cy+$labH-1),($cw*$S+1),($ch*$S+1))
  $gb.DrawString($names[$k][1],$font,$brush,$cx,($cy+1))
  $k++
}
$gb.Dispose()
$pB=Join-Path $root 'mod\work\round6\MON7-SCI-60x48-x4.png'
$B.Save($pB,[System.Drawing.Imaging.ImageFormat]::Png)
$B.Dispose()
"wrote $pB  ${W2}x${H2}   4x nearest"

foreach($c in $cells){ $c.Dispose() }

# flatness sanity at final size: the gate Check-PlaceholderArt would apply
''
'=== what Check-PlaceholderArt-style flatness would say about the NEW cells ==='
foreach($n in $names){
  $c = To60 (Join-Path $src ($n[0] + '.jpg'))
  $set=New-Object 'System.Collections.Generic.HashSet[int]'
  $counts=@{}
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    $px=$c.GetPixel($x,$y)
    $kk=($px.R -shl 16) -bor ($px.G -shl 8) -bor $px.B
    [void]$set.Add($kk)
    if($counts.ContainsKey($kk)){$counts[$kk]++}else{$counts[$kk]=1} } }
  $top=($counts.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1)
  $dom=[Math]::Round(100.0*$top.Value/($cw*$ch),1)
  '{0,-14} colours={1,5}  dominant={2,5}%' -f $n[1], $set.Count, $dom
  $c.Dispose()
}
