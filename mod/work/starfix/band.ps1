$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\fp\ukr_ui_factionpage.orig.tga')
$IW=$o.W

function RowMean($img,$y,$x0,$x1){
  $r=0;$g=0;$b=0;$c=0
  for($x=$x0;$x -le $x1;$x++){ $p=$img.Px[$y*$IW+$x]; $r+=(($p -shr 16)-band 0xFF);$g+=(($p -shr 8)-band 0xFF);$b+=($p-band 0xFF);$c++ }
  return @{R=($r/$c);G=($g/$c);B=($b/$c)}
}
function BandMetric($img,$x0,$x1,$y0,$y1,$label){
  $prev=$null; $jumps=@()
  for($y=$y0;$y -le $y1;$y++){
    $m=RowMean $img $y $x0 $x1
    if($prev -ne $null){
      $j=[math]::Abs($m.R-$prev.R)+[math]::Abs($m.G-$prev.G)+[math]::Abs($m.B-$prev.B)
      $jumps += $j
    }
    $prev=$m
  }
  $avg=($jumps|Measure-Object -Average).Average
  $mx=($jumps|Measure-Object -Maximum).Maximum
  Write-Output ("{0,-42} rows {1}-{2} x{3}-{4}: mean row-to-row jump {5:N2}, max {6:N2}" -f $label,$y0,$y1,$x0,$x1,$avg,$mx)
}
# filled area in NEW
BandMetric $n 410 470 430 460 'NEW  filled lower-gold x410-470'
# same rows in ORIGINAL (its own clean gold, x 600-660 well outside the device)
BandMetric $o 600 660 430 460 'ORIG same rows  x600-660 (clean)'
# filled area in NEW, blue field rows
BandMetric $n 410 470 200 240 'NEW  filled blue x410-470'
BandMetric $o 600 660 200 240 'ORIG same rows  x600-660 (clean)'
