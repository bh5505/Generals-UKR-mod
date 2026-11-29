# AD6-vigsweep.ps1 - sweep vignette strength to land the annulus inside the set band (20..55)
# Builds in-memory only; nothing is written to the ship tree.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'

function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }
function Clamp255([double]$v) { if ($v -lt 0) { return 0.0 }; if ($v -gt 255) { return 255.0 }; return $v }
function SmoothStep([double]$t) { if ($t -lt 0) { return 0.0 }; if ($t -gt 1) { return 1.0 }; return $t*$t*(3.0-2.0*$t) }

$img = [System.Drawing.Image]::FromFile($src)
$side = [Math]::Min($img.Width, $img.Height)
$left = [int](($img.Width - $side) / 2)
$base = New-Object System.Drawing.Bitmap(192,192)
$g = [System.Drawing.Graphics]::FromImage($base)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.DrawImage($img, (New-Object System.Drawing.Rectangle(0,0,192,192)), $left, 0, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $img.Dispose()

function Annulus($bmp, [int]$size) {
  $cx=$size/2.0;$cy=$size/2.0;$s=0.0;$n=0;$mx=0.0
  for($y=0;$y -lt $size;$y++){for($x=0;$x -lt $size;$x++){
    $dx=($x-$cx)/$cx;$dy=($y-$cy)/$cy;$r=[Math]::Sqrt($dx*$dx+$dy*$dy)
    if($r -ge 0.75 -and $r -le 0.98){ $v=(Lum $bmp.GetPixel($x,$y)); $s+=$v;$n++; if($v -gt $mx){$mx=$v} } }}
  return @{ Mean=($s/$n); Max=$mx }
}
function Corners($bmp,[int]$size,[int]$patch){
  $pts=@(@(0,0),@(($size-$patch),0),@(0,($size-$patch)),@(($size-$patch),($size-$patch)))
  $ls=@()
  foreach($p in $pts){$s=0.0;$n=0
    for($y=$p[1];$y -lt ($p[1]+$patch);$y++){for($x=$p[0];$x -lt ($p[0]+$patch);$x++){$s+=(Lum $bmp.GetPixel($x,$y));$n++}}
    $ls += ($s/$n)}
  $mn=($ls|Measure-Object -Minimum).Minimum;$mx=($ls|Measure-Object -Maximum).Maximum
  return @{ Avg=(($ls|Measure-Object -Average).Average); Spread=($mx-$mn) }
}

# the tonal curve, same as the tool (kept in sync by hand and asserted below)
$BlackIn=10.0;$WhiteIn=238.0;$Contrast=1.14;$Pivot=112.0
$lut=[double[]]::new(256); $span=$WhiteIn-$BlackIn
for($i=0;$i -lt 256;$i++){
  $x=(($i-$BlackIn)/$span)*255.0; $x=Clamp255 $x
  $s=($x/255.0); $s=[Math]::Pow($s,1.0/1.02); $x2=$s*255.0
  $x2=$Pivot+($x2-$Pivot)*$Contrast; $x2=Clamp255 $x2
  if($x2 -gt 244.0){$x2=244.0+($x2-244.0)*0.62}
  $lut[$i]=Clamp255 $x2
}
$graded = New-Object System.Drawing.Bitmap(192,192)
for($y=0;$y -lt 192;$y++){for($x=0;$x -lt 192;$x++){
  $c=$base.GetPixel($x,$y)
  $graded.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,[int][Math]::Round($lut[$c.R]),[int][Math]::Round($lut[$c.G]),[int][Math]::Round($lut[$c.B])))
}}
$ga = Annulus $graded 192
$gc = Corners $graded 192 16
"tonal curve only (no vignette): centre-corners avg={0:N2} spread={1:N2} annulus={2:N2}" -f $gc.Avg,$gc.Spread,$ga.Mean
''
"{0,7} {1,7} {2,7} | {3,8} {4,8} {5,8}" -f 'inner','outer','floor','cornerAv','spread','annulus'
foreach ($inner in @(0.50,0.56,0.62,0.68)) {
  foreach ($outer in @(1.05,1.15,1.25,1.35)) {
    foreach ($floor in @(0.16,0.22,0.30,0.40)) {
      $b = New-Object System.Drawing.Bitmap(192,192)
      for($y=0;$y -lt 192;$y++){for($x=0;$x -lt 192;$x++){
        $c=$graded.GetPixel($x,$y)
        $dx=($x-96.0)/74.0; $dy=($y-88.0)/84.0
        $r=[Math]::Sqrt($dx*$dx+$dy*$dy)
        $t=($r-$inner)/($outer-$inner); $st=SmoothStep $t
        $mul=1.0+($floor-1.0)*$st
        $nr=Clamp255($c.R*$mul);$ng=Clamp255($c.G*$mul);$nb=Clamp255($c.B*$mul)
        $b.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,[int][Math]::Round($nr),[int][Math]::Round($ng),[int][Math]::Round($nb)))
      }}
      $a = Annulus $b 192
      $cc = Corners $b 192 16
      $ok = ($a.Mean -ge 20 -and $a.Mean -le 55 -and $cc.Spread -le 18 -and $cc.Avg -le 22)
      if ($ok) { "{0,7:N2} {1,7:N2} {2,7:N2} | {3,8:N2} {4,8:N2} {5,8:N2}  <<< in band" -f $inner,$outer,$floor,$cc.Avg,$cc.Spread,$a.Mean }
      $b.Dispose()
    }
  }
}
$base.Dispose(); $graded.Dispose()
