# probe_capture_star.ps1 - locate the bright device in the Command Bar logo box of the
# shipped-build capture, and measure its colour and shape numerically.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$f = Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'
$bmp=[System.Drawing.Bitmap]::FromFile($f)
$W=$bmp.Width; $H=$bmp.Height
"capture ${W}x${H}"

# LockBits once - GetPixel in a 480k-pixel loop is minutes.
$rect = New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$data = $bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride = $data.Stride
$raw = New-Object byte[] ($stride*$H)
[System.Runtime.InteropServices.Marshal]::Copy($data.Scan0,$raw,0,$raw.Length)
$bmp.UnlockBits($data)

$pts = New-Object System.Collections.ArrayList
for($y=0;$y -lt $H;$y++){
  $row=$y*$stride
  for($x=0;$x -lt $W;$x++){
    $o=$row+$x*4
    $b0=[int]$raw[$o]; $g0=[int]$raw[$o+1]; $r0=[int]$raw[$o+2]
    $mx=[Math]::Max($r0,[Math]::Max($g0,$b0)); $mn=[Math]::Min($r0,[Math]::Min($g0,$b0))
    if($mx -ge 200 -and ($mx-$mn) -le 22){ [void]$pts.Add(@($x,$y,$r0,$g0,$b0)) }
  }
}
"near-white px in whole frame: $($pts.Count)"
if($pts.Count -gt 0){
  $xs=$pts|ForEach-Object{$_[0]}; $ys=$pts|ForEach-Object{$_[1]}
  $xmin=($xs|Measure-Object -Minimum).Minimum; $xmax=($xs|Measure-Object -Maximum).Maximum
  $ymin=($ys|Measure-Object -Minimum).Minimum; $ymax=($ys|Measure-Object -Maximum).Maximum
  "  full-frame bbox: x ${xmin}..${xmax}  y ${ymin}..${ymax}"
}

"--- bottom strip y>=470 near-white column density ---"
$colH=@{}
foreach($p in $pts){ if($p[1] -ge 470){ $k=[int]$p[0]; if($colH.ContainsKey($k)){$colH[$k]=$colH[$k]+1}else{$colH[$k]=1} } }
if($colH.Count -gt 0){
  $minx=($colH.Keys|Measure-Object -Minimum).Minimum; $maxx=($colH.Keys|Measure-Object -Maximum).Maximum
  "  columns: $minx .. $maxx ($($colH.Count) distinct)"
  ($colH.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 10)|ForEach-Object{"    x=$($_.Key) n=$($_.Value)"}
} else { "  none" }
