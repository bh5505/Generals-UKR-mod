# A16_AsciiMap.ps1 - coarse ASCII luminance map of a screenshot region.
#
# WHY: the fastest way to see WHERE the black is, without loading an image into context or trusting
# a crop. Each character is one block of BlockX x BlockY source pixels, shaded by mean luminance.
#   ' ' <16   '.' <40   ':' <70   '-' <110   '=' <160   '#' <205   '@' >=205
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [double]$TopFrac = 0.60,
  [double]$BotFrac = 1.00,
  [int]$Block = 8,
  [int]$MaxCols = 150
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$bmp=[System.Drawing.Bitmap]::FromFile((Resolve-Path $Path))
$W=$bmp.Width; $H=$bmp.Height
$y0=[int]($H*$TopFrac); $y1=[int]($H*$BotFrac)-1
if($y1 -ge $H){$y1=$H-1}
$step=$Block
if([Math]::Ceiling($W/$step) -gt $MaxCols){ $step=[Math]::Ceiling($W/$MaxCols) }
"file : $(Split-Path $Path -Leaf)  ${W}x${H}"
"band : y=$y0..$y1   block=${step}px   cols=$([Math]::Ceiling($W/$step)) rows=$([Math]::Ceiling(($y1-$y0+1)/$step))"
''
$chars=' .:-=#@'
for($y=$y0;$y -le $y1;$y+=$step){
  $line=''
  for($x=0;$x -lt $W;$x+=$step){
    $s=0.0;$n=0
    $ymax=[Math]::Min($y+$step-1,$y1); $xmax=[Math]::Min($x+$step-1,$W-1)
    for($yy=$y;$yy -le $ymax;$yy++){
      for($xx=$x;$xx -le $xmax;$xx++){
        $c=$bmp.GetPixel($xx,$yy)
        $s+=(0.299*$c.R+0.587*$c.G+0.114*$c.B); $n++
      }
    }
    $l=if($n){$s/$n}else{0}
    $idx = if($l -lt 16){0} elseif($l -lt 40){1} elseif($l -lt 70){2} elseif($l -lt 110){3} elseif($l -lt 160){4} elseif($l -lt 205){5} else {6}
    $line += $chars[$idx]
  }
  '{0,4} |{1}|' -f $y, $line
}
$bmp.Dispose()
''
'legend: " "=black(<16) "."=dark(<40) ":"=dim(<70) "-"=mid(<110) "="=light(<160) "#"=bright(<205) "@"=white'
