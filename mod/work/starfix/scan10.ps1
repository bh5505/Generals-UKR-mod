$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName PresentationCore

function PngAlphaShape([string]$path) {
  $bmp = [System.Drawing.Bitmap]::FromFile($path)
  $W=$bmp.Width; $H=$bmp.Height
  $m = New-Object 'bool[]' ($W*$H)
  $minx=$W;$maxx=-1;$miny=$H;$maxy=-1
  for($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){
    $a = $bmp.GetPixel($x,$y).A
    if($a -gt 8){ $m[$y*$W+$x]=$true
      if($x -lt $minx){$minx=$x}; if($x -gt $maxx){$maxx=$x}
      if($y -lt $miny){$miny=$y}; if($y -gt $maxy){$maxy=$y} }
  }}
  Write-Output "===== $([System.IO.Path]::GetFileName($path))  ${W}x${H}  bbox x[$minx..$maxx] y[$miny..$maxy]"
  $bmp.Dispose()
  # print bbox crop as ascii, 79 cols
  $cw = $maxx-$minx+1; $ch = $maxy-$miny+1
  $cols = 76
  $step = [math]::Max(1, [int][math]::Ceiling($cw/$cols))
  $rows = [int][math]::Ceiling($ch/$step)
  for($ry=0;$ry -lt $rows;$ry++){
    $sb = New-Object System.Text.StringBuilder
    for($cx=0;$cx -lt $cols;$cx++){
      $c=0;$t=0
      for($yy=$miny+$ry*$step;$yy -lt [math]::Min($miny+($ry+1)*$step,$maxy+1);$yy++){
        for($xx=$minx+$cx*$step;$xx -lt [math]::Min($minx+($cx+1)*$step,$maxx+1);$xx++){
          if($xx -gt $maxx){continue}; $t++; if($m[$yy*$W+$xx]){$c++} }
      }
      $f = if($t -gt 0){$c/$t}else{0}
      $chr = if($f -ge 0.85){'#'} elseif($f -ge 0.4){'+'} elseif($f -gt 0){'.'} else {' '}
      [void]$sb.Append($chr)
    }
    Write-Output $sb.ToString()
  }
  Write-Output ""
}

PngAlphaShape 'C:\Users\libby\Default Project\mod\artwork\emblems\tryzub.png'
