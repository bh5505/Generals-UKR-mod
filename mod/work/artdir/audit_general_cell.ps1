# audit_general_cell.ps1 - audit ukr_cb_small.tga General-button cell + factionpage.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'

function TgaBytes([string]$p){
  $b=[IO.File]::ReadAllBytes($p)
  @{ B=$b; W=([int]$b[12] -bor ([int]$b[13] -shl 8)); H=([int]$b[14] -bor ([int]$b[15] -shl 8))
     Bpp=[int]$b[16]; Desc=[int]$b[17]; Off=(18+[int]$b[0]); Top=[bool]([int]$b[17] -band 0x20) }
}
function GetPx($t,[int]$x,[int]$y){
  $row = if($t.Top){$y}else{$t.H-1-$y}
  $o=$t.Off+($row*$t.W+$x)*4
  @([int]$t.B[$o+2],[int]$t.B[$o+1],[int]$t.B[$o],[int]$t.B[$o+3])
}

$f=Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_small.tga'
$t=TgaBytes $f
"=== ukr_cb_small.tga  $($t.W)x$($t.H) desc=0x{0:X2} top={1} ===" -f $t.Desc,$t.Top

function AuditCell($t,[string]$label,[int]$cx0,[int]$cy0,[int]$cx1,[int]$cy1){
  $bright=0;$gold=0;$white=0;$blue=0;$dark=0;$other=0;$n=0
  $x0=9999;$x1=-1;$y0=9999;$y1=-1
  $wr=0;$wg=0;$wb=0
  for($y=$cy0;$y -le $cy1;$y++){ for($x=$cx0;$x -le $cx1;$x++){
    $p=GetPx $t $x $y; $r=$p[0];$g=$p[1];$b=$p[2];$a=$p[3]
    $n++
    $mx=[Math]::Max($r,[Math]::Max($g,$b));$mn=[Math]::Min($r,[Math]::Min($g,$b))
    if($mx -lt 55){ $dark++ }
    elseif(($mx-$mn) -le 30 -and $mx -ge 165){ $white++; $wr+=$r;$wg+=$g;$wb+=$b
      if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y} }
    elseif($r -gt 130 -and $g -gt 100 -and $b -lt 125 -and ($r-$b) -gt 45){ $gold++ }
    elseif($b -gt $r+15){ $blue++ }
    else { $other++ }
  }}
  "--- $label  ($cx0,$cy0)-($cx1,$cy1) = $n px ---"
  "    white {0,6} ({1:N1}%)   gold {2,6}   blue {3,6}   dark {4,6}   other {5,6}" -f `
     $white,(100.0*$white/$n),$gold,$blue,$dark,$other
  if($white -gt 0){
    "    white bbox: x ${x0}..${x1}  y ${y0}..${y1}  ($($x1-$x0+1)x$($y1-$y0+1))"
    "    white mean: #{0:X2}{1:X2}{2:X2}" -f [int]($wr/$white),[int]($wg/$white),[int]($wb/$white)
  }
}

AuditCell $t 'General enable cell'  137 65 202 94
AuditCell $t 'General hot     '     205 65 270 94
AuditCell $t 'General pushed  '     273 65 338 94
AuditCell $t 'General disabled'     341 65 406 94
