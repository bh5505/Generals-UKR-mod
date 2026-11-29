# ValueStructureCheck.ps1 - prove (or disprove) that the hue shift preserved the VALUE ladder.
# The user's condition: "If the hue shift collapses two tones into one, every icon loses its
# depth and we get the flat blob failure." So compare each icon's luminance distribution
# before and after: same mean? same spread? same number of distinct brightness bands?
param(
  [string]$DirA = '', [string]$DirB = '', [int]$W = 60, [int]$H = 48
)
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
if (-not $DirA) { $DirA = Join-Path $ROOT 'mod\work\artdir\pal_olive' }
if (-not $DirB) { $DirB = Join-Path $ROOT 'mod\work\artdir\pal_steel' }

function Load-Rgba([string]$p,[int]$w,[int]$h){
  $b=[IO.File]::ReadAllBytes($p)
  $top=[bool]([int]$b[17] -band 0x20); $off=18+[int]$b[0]
  $out=New-Object 'byte[]' ($w*$h*4)
  for($y=0;$y -lt $h;$y++){
    $row=if($top){$y}else{$h-1-$y}
    for($x=0;$x -lt $w;$x++){
      $o=$off+($row*$w+$x)*4; $d=($y*$w+$x)*4
      $out[$d]=$b[$o+2]; $out[$d+1]=$b[$o+1]; $out[$d+2]=$b[$o]; $out[$d+3]=255
    }
  }
  $out
}
# distinct brightness BANDS = how many separable value steps the icon actually uses after
# quantising to 16 levels and dropping bands with <1% of pixels (noise).
function Bands([byte[]]$px,[int]$np){
  $h=New-Object 'int[]' 16
  for($i=0;$i -lt $np;$i++){
    $l=0.299*$px[$i*4]+0.587*$px[$i*4+1]+0.114*$px[$i*4+2]
    $b=[Math]::Min(15,[int]($l/16)); $h[$b]++
  }
  $n=0
  for($k=0;$k -lt 16;$k++){ if($h[$k] -gt ($np*0.01)){ $n++ } }
  return $n
}
function Stats([byte[]]$px,[int]$np){
  $s=0.0; $s2=0.0
  for($i=0;$i -lt $np;$i++){
    $l=0.299*$px[$i*4]+0.587*$px[$i*4+1]+0.114*$px[$i*4+2]
    $s+=$l; $s2+=$l*$l
  }
  $m=$s/$np
  $v=[Math]::Sqrt([Math]::Max(0.0,$s2/$np - $m*$m))
  return @{ Mean=$m; Sd=$v }
}

$files = Get-ChildItem $DirA -Filter '*_60.tga' | Sort-Object Name
$np=$W*$H
$rows=@()
$fails=0
Write-Output "icon                          meanA  meanB  d_mean   sdA   sdB  d_sd   bandsA bandsB  verdict"
Write-Output ("-"*104)
foreach($f in $files){
  $fb = Join-Path $DirB $f.Name
  if(-not (Test-Path $fb)){ continue }
  $pa = Load-Rgba $f.FullName $W $H
  $pb = Load-Rgba $fb $W $H
  $sa = Stats $pa $np; $sb = Stats $pb $np
  $bA = Bands $pa $np; $bB = Bands $pb $np
  $dm = $sb.Mean - $sa.Mean
  $ds = $sb.Sd - $sa.Sd
  # PASS = mean within 12 luma units, sd within 25% of the original, and band count not reduced
  $ok = ([Math]::Abs($dm) -le 12.0) -and ([Math]::Abs($ds) -le (0.25*$sa.Sd)) -and ($bB -ge $bA)
  if(-not $ok){ $fails++ }
  $nm = $f.Name -replace '_60\.tga$',''
  Write-Output ("{0,-28} {1,5:N1} {2,5:N1} {3,7:N1} {4,5:N1} {5,5:N1} {6,6:N1} {7,6} {8,6}  {9}" -f `
    $nm,$sa.Mean,$sb.Mean,$dm,$sa.Sd,$sb.Sd,$ds,$bA,$bB,$(if($ok){'PASS'}else{'FAIL'}))
}
Write-Output ""
if($fails -eq 0){
  Write-Output "VALUE STRUCTURE: PASS - every icon kept its mean brightness, its contrast spread and its band count."
} else {
  Write-Output "VALUE STRUCTURE: FAIL ($fails icon(s)) - the hue shift degraded the form-carrying ramp."
}
