# probe_star_px.ps1 - what colours are the star pixels actually, per General cell?
param([int]$X0,[int]$Y0,[int]$X1,[int]$Y1,[string]$Label)
$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_small.tga'
$b=[IO.File]::ReadAllBytes($p)
$W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
$off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
"=== $Label  ($X0,$Y0)-($X1,$Y1) ==="
# print a compact grid of luminance levels + a colour code per pixel
for($y=$Y0;$y -le $Y1;$y++){
  $row=if($top){$y}else{$H-1-$y}
  $s=''
  for($x=$X0;$x -le $X1;$x++){
    $o=$off+($row*$W+$x)*4
    $bb=[int]$b[$o]; $gg=[int]$b[$o+1]; $rr=[int]$b[$o+2]
    $mx=[Math]::Max($rr,[Math]::Max($gg,$bb));$mn=[Math]::Min($rr,[Math]::Min($gg,$bb))
    $sat=$mx-$mn
    $ch='.'
    if($mx -ge 230){ $ch='#' }
    elseif($mx -ge 190){ $ch='O' }
    elseif($mx -ge 150){ $ch='o' }
    elseif($mx -ge 110){ $ch='+' }
    elseif($mx -ge 70){ $ch='-' }
    elseif($mx -ge 35){ $ch=',' }
    $s+=$ch
  }
  "{0,4} {1}" -f $y,$s
}
# sample a few bright pixels' RGB
"--- bright pixel RGB samples ---"
$cnt=0
for($y=$Y0;$y -le $Y1 -and $cnt -lt 14;$y++){
  $row=if($top){$y}else{$H-1-$y}
  for($x=$X0;$x -le $X1 -and $cnt -lt 14;$x++){
    $o=$off+($row*$W+$x)*4
    $bb=[int]$b[$o];$gg=[int]$b[$o+1];$rr=[int]$b[$o+2]
    if([Math]::Max($rr,[Math]::Max($gg,$bb)) -ge 150){
      "   ($x,$y) rgb=$rr,$gg,$bb  hex=#{0:X2}{1:X2}{2:X2}" -f $rr,$gg,$bb
      $cnt++
    }
  }
}
