Add-Type -AssemblyName System.Drawing
$w=100; $h=100
$bmp=New-Object System.Drawing.Bitmap($w,$h)
for($y=0;$y -lt $h;$y++){ for($x=0;$x -lt $w;$x++){ $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,40,40,40)) } }
$target=11.0
$px=6; $py=6
$pts=@(@(0,0),@(($w-$px),0),@(0,($h-$py)),@(($w-$px),($h-$py)))
$s=0.0;$n=0
foreach($q in $pts){ for($y=$q[1];$y -lt ($q[1]+$py);$y++){ for($x=$q[0];$x -lt ($q[0]+$px);$x++){ $c=$bmp.GetPixel($x,$y); $s+=0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $n++ } } }
$cur=$s/$n
"cur=$cur scale=$($target/$cur)"
$scale=$target/$cur
$cx=$w/2.0; $cy=$h/2.0; $rx=$w*0.40; $ry=$h*0.46; $floor=0.10
# test one corner pixel
$x=0;$y=0
$dx=($x-$cx)/$rx; $dy=($y-$cy)/$ry
$r=[Math]::Sqrt($dx*$dx+$dy*$dy)
"corner r=$r"
$t=($r-1.0)/0.45
if($t -gt 1.0){$t=1.0}
$sm=$t*$t*(3.0-2.0*$t)
$m = 1.0 + ($scale-$floor)*$sm
"t=$t sm=$sm m=$m"
