# A16_FindWells.ps1 - find rectangular FLAT-BLACK UI wells anywhere in a screenshot.
#
# WHY: every static gate passes while the user sees black tiles. Rather than assume a layout, scan for
# the physical signature of an empty button: a large axis-aligned block where nearly every pixel is
# near-black AND the block is bounded by clearly non-black chrome. Report coordinates + size so the
# tiles can be mapped back to command-bar slots.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$DarkThresh=30,
  [int]$MinW=34,
  [int]$MinH=26,
  [double]$MinFill=0.93,
  [double]$TopSkipFrac=0.0
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$bmp=[System.Drawing.Bitmap]::FromFile((Resolve-Path $Path))
$W=$bmp.Width; $H=$bmp.Height
"file: $(Split-Path $Path -Leaf)  ${W}x${H}"

$yStart=[int]($H*$TopSkipFrac)
$dk=New-Object 'byte[]' ($W*$H)
for($y=$yStart;$y -lt $H;$y++){
  $row=$y*$W
  for($x=0;$x -lt $W;$x++){
    $c=$bmp.GetPixel($x,$y)
    $dk[$row+$x]= if(((0.299*$c.R+0.587*$c.G+0.114*$c.B) -lt $DarkThresh)){1}else{0}
  }
}
$bmp.Dispose()

# integral image, flat
$iw=$W+1
$ii=New-Object 'int[]' (($W+1)*($H+1))
for($y=0;$y -lt $H;$y++){
  $r0=$y*$W; $i0=$y*$iw; $i1=($y+1)*$iw
  for($x=0;$x -lt $W;$x++){
    $ii[$i1+$x+1] = $dk[$r0+$x] + $ii[$i0+$x+1] + $ii[$i1+$x] - $ii[$i0+$x]
  }
}
function DarkCount([int]$x0,[int]$y0,[int]$x1,[int]$y1){
  $ii[($y1+1)*$iw+($x1+1)] - $ii[$y0*$iw+($x1+1)] - $ii[($y1+1)*$iw+$x0] + $ii[$y0*$iw+$x0]
}

$found=New-Object System.Collections.Generic.List[object]
$claimed=New-Object 'byte[]' ($W*$H)

for($y=$yStart;$y -le $H-$MinH;$y++){
  for($x=0;$x -le $W-$MinW;$x++){
    if($claimed[$y*$W+$x]){continue}
    $bw=0
    for($w=$MinW;$w -le 96 -and ($x+$w) -le $W;$w+=2){
      $dc=DarkCount $x $y ($x+$w-1) ($y+$MinH-1)
      if($dc -ge ($w*$MinH*$MinFill)){ $bw=$w } else { break }
    }
    if($bw -lt $MinW){continue}
    $bh=0
    for($h=$MinH;$h -le 96 -and ($y+$h) -le $H;$h+=2){
      $dc=DarkCount $x $y ($x+$bw-1) ($y+$h-1)
      if($dc -ge ($bw*$h*$MinFill)){ $bh=$h } else { break }
    }
    if($bh -lt $MinH){continue}
    $rightBright=0; $botBright=0
    if(($x+$bw) -lt $W){ for($yy=$y;$yy -lt $y+$bh;$yy++){ if($dk[$yy*$W+($x+$bw)] -eq 0){$rightBright++} } }
    if(($y+$bh) -lt $H){ for($xx=$x;$xx -lt $x+$bw;$xx++){ if($dk[($y+$bh)*$W+$xx] -eq 0){$botBright++} } }
    if($rightBright -lt ($bh*0.5) -or $botBright -lt ($bw*0.5)){ continue }
    for($yy=$y;$yy -lt $y+$bh;$yy++){ for($xx=$x;$xx -lt $x+$bw;$xx++){ $claimed[$yy*$W+$xx]=1 } }
    $found.Add([pscustomobject]@{X=$x;Y=$y;W=$bw;H=$bh;Area=($bw*$bh)})
  }
}

"wells found: $($found.Count)"
''
'{0,-6} {1,-6} {2,-5} {3,-5} {4,-7}  {5}' -f 'x','y','w','h','area','guess'
'-'*64
foreach($f in ($found | Sort-Object Area -Descending)){
  $g=''
  if($f.H -ge 40 -and $f.H -le 56 -and $f.W -ge 56 -and $f.W -le 68){ $g='<- 60x48 button well' }
  '{0,-6} {1,-6} {2,-5} {3,-5} {4,-7}  {5}' -f $f.X,$f.Y,$f.W,$f.H,$f.Area,$g
}
