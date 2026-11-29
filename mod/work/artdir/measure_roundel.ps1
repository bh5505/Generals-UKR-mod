# measure_roundel.ps1 - locate + measure the roundel in both carriers, and test whether
# their centre devices have the same silhouette (i.e. whether one is a resample of the other).
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'

function LoadTga([string]$p){
  $bytes=[IO.File]::ReadAllBytes($p)
  $W=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $H=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
  $off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
  $R=New-Object 'int[]' ($W*$H); $G=New-Object 'int[]' ($W*$H); $B=New-Object 'int[]' ($W*$H); $A=New-Object 'int[]' ($W*$H)
  for($y=0;$y -lt $H;$y++){
    $row=if($top){$y}else{$H-1-$y}
    for($x=0;$x -lt $W;$x++){
      $o=$off+($row*$W+$x)*4; $i=$y*$W+$x
      $B[$i]=[int]$bytes[$o]; $G[$i]=[int]$bytes[$o+1]; $R[$i]=[int]$bytes[$o+2]; $A[$i]=[int]$bytes[$o+3]
    }
  }
  @{ W=$W; H=$H; R=$R; G=$G; B=$B; A=$A; Desc=[int]$bytes[17] }
}

function IsGold([int]$r,[int]$g,[int]$b){
  # the roundel's gold: high r, mid-high g, low b, warm
  if($r -lt 110){ return $false }
  if(($r-$b) -lt 45){ return $false }
  if($g -lt 70){ return $false }
  return (($g - $b) -gt 25)
}
function IsBlue([int]$r,[int]$g,[int]$b){ return ($b -gt $r + 18 -and $b -gt 45) }

function Measure-Roundel([string]$path,[string]$label,[int]$srchW,[int]$srchH){
  $im=LoadTga $path
  $W=$im.W;$H=$im.H
  "=== $label  ${W}x${H}  desc=0x{0:X2}" -f $im.Desc
  # gold extent over the search window -> ring bbox
  $gx0=$W;$gx1=-1;$gy0=$H;$gy1=-1
  for($y=0;$y -lt [Math]::Min($srchH,$H);$y++){
    for($x=0;$x -lt [Math]::Min($srchW,$W);$x++){
      $i=$y*$W+$x
      if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){
        if($x -lt $gx0){$gx0=$x}; if($x -gt $gx1){$gx1=$x}
        if($y -lt $gy0){$gy0=$y}; if($y -gt $gy1){$gy1=$y}
      }
    }
  }
  $cx=($gx0+$gx1)/2.0; $cy=($gy0+$gy1)/2.0
  $rx=($gx1-$gx0+1)/2.0; $ry=($gy1-$gy0+1)/2.0
  "  roundel bbox x ${gx0}..${gx1}  y ${gy0}..${gy1}"
  "  centre ({0:N2},{1:N2})  rx {2:N2}  ry {3:N2}  ratio {4:N3}" -f $cx,$cy,$rx,$ry,($rx/$ry)

  # radial scan at 0 deg (to the right) and 180: where does gold/blue sit?
  "  --- horizontal scan through centre (sampled every {0} px): gold=G blue=B other=. ---" -f ([Math]::Max(1,[int]($rx/40)))
  $step=[Math]::Max(1,[int]($rx/40))
  foreach($dir in @(-1,1)){
    $s=''
    for($d=0;$d -le [int]$rx;$d+=$step){
      $x=[int][Math]::Round($cx+$dir*$d); if($x -lt 0 -or $x -ge $W){$s+=' ';continue}
      $y=[int][Math]::Round($cy); $i=$y*$W+$x
      if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){ $s+='G' }
      elseif(IsBlue $im.R[$i] $im.G[$i] $im.B[$i]){ $s+='B' }
      else { $s+='.' }
    }
    if($dir -lt 0){ $s = ($s.ToCharArray()|ForEach-Object{$_}) -join '' ; "   dir=-1: $s" } else { "   dir=+1: $s" }
  }
  # vertical scan
  "  --- vertical scan ---"
  foreach($dir in @(-1,1)){
    $s=''
    for($d=0;$d -le [int]$ry;$d+=$step){
      $y=[int][Math]::Round($cy+$dir*$d); if($y -lt 0 -or $y -ge $H){$s+=' ';continue}
      $x=[int][Math]::Round($cx); $i=$y*$W+$x
      if(IsGold $im.R[$i] $im.G[$i] $im.B[$i]){ $s+='G' }
      elseif(IsBlue $im.R[$i] $im.G[$i] $im.B[$i]){ $s+='B' }
      else { $s+='.' }
    }
    "   dir=$dir : $s"
  }
  # the blue region's vertical extent and the blue/gold split
  $bx0=$W;$bx1=-1;$by0=$H;$by1=-1;$nb=0
  for($y=0;$y -lt [Math]::Min($srchH,$H);$y++){
    for($x=0;$x -lt [Math]::Min($srchW,$W);$x++){
      $i=$y*$W+$x
      if(IsBlue $im.R[$i] $im.G[$i] $im.B[$i]){
        $nb++; if($x -lt $bx0){$bx0=$x}; if($x -gt $bx1){$bx1=$x}
        if($y -lt $by0){$by0=$y}; if($y -gt $by1){$by1=$y}
      }
    }
  }
  "  blue field: $nb px, bbox x ${bx0}..${bx1} y ${by0}..${by1}"
  "  blue band as fraction of roundel height: top {0:N3}  bottom {1:N3}" -f (($by0-$gy0)/(2.0*$ry)),(($by1-$gy0)/(2.0*$ry))
  return @{ CX=$cx; CY=$cy; RX=$rx; RY=$ry }
}

$m1 = Measure-Roundel (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga') 'ukr_cb_logo.tga' 256 128 
""
$m1 = Measure-Roundel (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_ui_factionpage.tga') 'ukr_ui_factionpage.tga' 800 600
""
"=== scale check ==="
"  cb_logo rx = " + $m1.RX
"  factionpg rx = " + $m2.RX
"  ratio = " + [Math]::Round($m2.RX / $m1.RX,3)







