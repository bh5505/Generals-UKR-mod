# A16_BarScan.ps1 - find flat-black tiles in the command bar of an in-game screenshot.
#
# WHY: static analysis says every slot resolves; the user's screenshot says a third of the bar is
# black. The only way to settle it is to measure the drawing, not the data. This scans the bottom
# band of a capture for axis-aligned 60x48-ish blocks that are (a) uniformly dark and (b) bordered
# by non-black chrome - i.e. an empty button well.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [double]$BandTopFrac = 0.72,
  [int]$DarkThresh = 42,
  [int]$FlatRange = 14
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$bmp=[System.Drawing.Bitmap]::FromFile((Resolve-Path $Path))
$w=$bmp.Width; $h=$bmp.Height
"file : $(Split-Path $Path -Leaf)  ${w}x${h}"

# --- luma grid for the band ---
$y0=[int]($h*$BandTopFrac)
$lw=$w; $lh=$h-$y0
$lum=New-Object 'int[,]' $lh,$lw
for($y=0;$y -lt $lh;$y++){
  for($x=0;$x -lt $lw;$x++){
    $c=$bmp.GetPixel($x,$y0+$y)
    $lum[$y,$x]=[int](0.299*$c.R+0.587*$c.G+0.114*$c.B)
  }
}
$bmp.Dispose()
"band : y=$y0..$($h-1)  ($lh rows scanned)"
''

# --- column profile: how much of the band is dark, per column ---
# The command bar occupies the bottom of the screen. Find columns that are dark through most of the
# bar height - those are the empty wells.
$barTop=0
for($y=0;$y -lt $lh;$y++){
  $dark=0
  for($x=0;$x -lt $lw;$x+=2){ if($lum[$y,$x] -lt $DarkThresh){$dark++} }
  if($dark -gt ($lw/2*0.7)){ $barTop=$y; break }
}
"first mostly-dark row in band : y=$($y0+$barTop)"

# --- scan for uniform dark rectangles: coalesce dark columns into runs ---
$colDark=New-Object 'int[]' $lw
for($x=0;$x -lt $lw;$x++){
  $d=0
  for($y=$barTop;$y -lt $lh;$y++){ if($lum[$y,$x] -lt $DarkThresh){$d++} }
  $colDark[$x]=$d
}
$runs=New-Object System.Collections.Generic.List[object]
$x=0
while($x -lt $lw){
  if($colDark[$x] -gt (($lh-$barTop)*0.5)){
    $s=$x
    while($x -lt $lw -and $colDark[$x] -gt (($lh-$barTop)*0.5)){$x++}
    $runs.Add([pscustomobject]@{X0=$s;X1=$x-1;W=$x-$s}); continue
  }
  $x++
}
"dark column runs (>=50% of bar height dark): $($runs.Count)"
''
'{0,-6} {1,-6} {2,-6} {3,10} {4,10} {5,8}  {6}' -f 'x0','x1','w','meanLum','range','%dark','verdict'
'-'*72
$blackWells=0
foreach($r in $runs){
  if($r.W -lt 12){ continue }
  $sum=0; $n=0; $mn=255; $mx=0; $dark=0
  for($y=$barTop;$y -lt $lh;$y++){
    for($xx=$r.X0;$xx -le $r.X1;$xx++){
      $v=$lum[$y,$xx]; $sum+=$v; $n++; if($v -lt $mn){$mn=$v}; if($v -gt $mx){$mx=$v}; if($v -lt $DarkThresh){$dark++}
    }
  }
  if($n -eq 0){continue}
  $mean=[int]($sum/$n); $rng=$mx-$mn; $pct=[int]($dark*100/$n)
  $verdict=''
  if($mean -lt $DarkThresh -and $rng -lt $FlatRange){ $verdict='<<< FLAT BLACK TILE'; $blackWells++ }
  elseif($mean -lt $DarkThresh){ $verdict='black-ish' }
  '{0,-6} {1,-6} {2,-6} {3,10} {4,10} {5,8}  {6}' -f $r.X0,$r.X1,$r.W,$mean,$rng,$pct,$verdict
}
''
"flat-black column runs : $blackWells"
