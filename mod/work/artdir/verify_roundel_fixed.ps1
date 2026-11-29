# verify_roundel_fixed.ps1 - is the star actually gone from the two roundel carriers?
# Compares each live file against the pre-change backup inside the former star device bbox.
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
function Load-Tga([string]$p){
  $bytes=[IO.File]::ReadAllBytes($p)
  $w=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $h=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
  $R=New-Object 'int[]' ($w*$h);$G=New-Object 'int[]' ($w*$h);$B=New-Object 'int[]' ($w*$h)
  for($y=0;$y -lt $h;$y++){
    $row=if($top){$y}else{$h-1-$y}
    for($x=0;$x -lt $w;$x++){ $o=$off+($row*$w+$x)*4; $i=$y*$w+$x
      $B[$i]=[int]$bytes[$o];$G[$i]=[int]$bytes[$o+1];$R[$i]=[int]$bytes[$o+2] }
  }
  @{W=$w;H=$h;R=$R;G=$G;B=$B}
}
function GoldCount($im,[int]$x0,[int]$y0,[int]$x1,[int]$y1){
  $n=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
    $i=$y*$im.W+$x; $r=$im.R[$i];$g=$im.G[$i];$b=$im.B[$i]
    if($r -ge 110 -and ($r-$b) -ge 45 -and $g -ge 70 -and (($g-$b) -gt 25)){ $n++ }
  }}
  $n
}
function DarkCount($im,[int]$x0,[int]$y0,[int]$x1,[int]$y1){
  $n=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
    $i=$y*$im.W+$x
    $l=0.299*$im.R[$i]+0.587*$im.G[$i]+0.114*$im.B[$i]
    if($l -lt 60){ $n++ }
  }}
  $n
}
$cases=@(
  @{N='ukr_cb_logo.tga';        B='mod\work\artdir\backup-pre-tryzub\ukr_cb_logo.tga';        X0=44;Y0=34;X1=96;Y1=73},
  @{N='ukr_ui_factionpage.tga'; B='mod\work\artdir\backup-pre-tryzub\ukr_ui_factionpage.tga'; X0=250;Y0=184;X1=548;Y1=400}
)
foreach($c in $cases){
  $live = Load-Tga (Join-Path $ROOT ('mod\uk\Art\Textures\'+$c.N))
  $bak  = Load-Tga (Join-Path $ROOT $c.B)
  $gA = GoldCount  $bak  $c.X0 $c.Y0 $c.X1 $c.Y1
  $gB = GoldCount  $live $c.X0 $c.Y0 $c.X1 $c.Y1
  $dA = DarkCount  $bak  $c.X0 $c.Y0 $c.X1 $c.Y1
  $dB = DarkCount  $live $c.X0 $c.Y0 $c.X1 $c.Y1
  Write-Output ("=== {0}  device bbox ({1},{2})..({3},{4})" -f $c.N,$c.X0,$c.Y0,$c.X1,$c.Y1)
  Write-Output ("   gold inside device: {0,6} (backup) -> {1,6} (live)   delta {2:+0;-0}" -f $gA,$gB,($gB-$gA))
  Write-Output ("   dark inside device: {0,6} (backup) -> {1,6} (live)   delta {2:+0;-0}" -f $dA,$dB,($dB-$dA))
  # a star is ~45% fill of its bbox in gold; a tryzub is ~35% and much taller than wide
  $area = ($c.X1-$c.X0+1)*($c.Y1-$c.Y0+1)
  Write-Output ("   gold fill pct:      {0,6:N1}% (backup) -> {1,6:N1}% (live)" -f (100.0*$gA/$area),(100.0*$gB/$area))
}

