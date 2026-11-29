# ART-StarGeom.ps1 - per-cell star bbox + colour for a known star device region.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [Parameter(Mandatory=$true)][string]$Cells,
  [string]$Hex = 'FFFFFF',
  [int]$Tol = 70
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8)); $H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$off = 18 + [int]$b[0]; $top = [bool]([int]$b[17] -band 0x20)
$tr=[Convert]::ToInt32($Hex.Substring(0,2),16);$tg=[Convert]::ToInt32($Hex.Substring(2,2),16);$tb=[Convert]::ToInt32($Hex.Substring(4,2),16)
function RGB([int]$x,[int]$y){ $row= if($top){$y}else{$H-1-$y}; $o=$off+($row*$W+$x)*4
  return ,@([int]$b[$o+2],[int]$b[$o+1],[int]$b[$o],[int]$b[$o+3]) }
function C([int]$x,[int]$y){ $a=RGB $x $y; return $a }
"FILE $([System.IO.Path]::GetFileName($File)) ${W}x${H}"
foreach ($spec in ($Cells -split ';')) {
  if (-not $spec.Trim()) { continue }
  $p=$spec -split ':'; $name=$p[0]; $r=($p[1] -split ',')
  $x0=[int]$r[0];$y0=[int]$r[1];$x1=[int]$r[2];$y1=[int]$r[3]
  $dx0=$W;$dx1=-1;$dy0=$H;$dy1=-1;$n=0;$sr=0;$sg=0;$sb=0
  for($y=$y0;$y -le $y1;$y++){ for($x=$x0;$x -le $x1;$x++){
    $c=RGB $x $y
    if ([Math]::Abs($c[0]-$tr) -le $Tol -and [Math]::Abs($c[1]-$tg) -le $Tol -and [Math]::Abs($c[2]-$tb) -le $Tol) {
      $n++; $sr+=$c[0]; $sg+=$c[1]; $sb+=$c[2]
      if($x -lt $dx0){$dx0=$x}; if($x -gt $dx1){$dx1=$x}; if($y -lt $dy0){$dy0=$y}; if($y -gt $dy1){$dy1=$y} } } }
  if($n -eq 0){ "  {0,-3} no device pixels" -f $name; continue }
  $dw=$dx1-$dx0+1; $dh=$dy1-$dy0+1
  "  {0,-3} device ({1},{2})..({3},{4}) = {5}x{6} ? px={7}  meanRGB=({8},{9},{10})  rel=({11},{12}) size {13}x{14}" -f `
    $name,$dx0,$dy0,$dx1,$dy1,$dw,$dh,$n,[int]($sr/$n),[int]($sg/$n),[int]($sb/$n),($dx0-$x0),($dy0-$y0),$dw,$dh
  # cell geometry: field corners, stripe, outline
  $t1 = RGB $x0 $y0;        $h1 = "#{0:X2}{1:X2}{2:X2}" -f $t1[0],$t1[1],$t1[2]
  $t2 = RGB ($x1) $y0;      $h2 = "#{0:X2}{1:X2}{2:X2}" -f $t2[0],$t2[1],$t2[2]
  $t3 = RGB $x0 ($y1);      $h3 = "#{0:X2}{1:X2}{2:X2}" -f $t3[0],$t3[1],$t3[2]
  $t4 = RGB ($x1) ($y1);    $h4 = "#{0:X2}{1:X2}{2:X2}" -f $t4[0],$t4[1],$t4[2]
  "       cell corners TL=$h1 TR=$h2 BL=$h3 BR=$h4"
  # column of colours at cell centre for stripe detection
  $cx=[int](($x0+$x1)/2)
  $colStr=@(); for($y=$y0;$y -le [Math]::Min($y0+8,$y1);$y++){ $c=RGB $cx $y; $colStr += ("#{0:X2}{1:X2}{2:X2}" -f $c[0],$c[1],$c[2]) }
  "       centre column top rows: " + ($colStr -join ' ')
}
