# AD7-bgmatch.ps1 - do the new sci cells share the vehicle cameos' charcoal background?
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function ReadTgaTop([string]$p) {
  $b=[System.IO.File]::ReadAllBytes($p)
  $w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
  $div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18
  if($b[0] -ne 0){$off += [int]$b[0]}
  $rgb=New-Object byte[] ($w*$h*3)
  for($y=0;$y -lt $h;$y++){ $sy= if($top){$y}else{$h-1-$y}
    $srow=$off+$sy*$w*$div; $drow=$y*$w*3
    for($x=0;$x -lt $w;$x++){ $i=$srow+$x*$div
      $rgb[$drow+$x*3]=$b[$i+2]; $rgb[$drow+$x*3+1]=$b[$i+1]; $rgb[$drow+$x*3+2]=$b[$i] } }
  return [pscustomobject]@{W=$w;H=$h;RGB=$rgb}
}
# corner mean over a 6x6 patch, in a cell at (L,T) size (cw,ch)
function Corner($tg,$Left,$TopP,$cw,$ch){
  $xs=@($Left,($Left+$cw-6),$Left,($Left+$cw-6)); $ys=@($TopP,$TopP,($TopP+$ch-6),($TopP+$ch-6))
  $tot=0.0
  for($k=0;$k -lt 4;$k++){
    $s=0.0;$n=0
    for($y=$ys[$k];$y -lt ($ys[$k]+6);$y++){ for($x=$xs[$k];$x -lt ($xs[$k]+6);$x++){
      $i=($y*$tg.W+$x)*3
      $s += 0.2126*$tg.RGB[$i]+0.7152*$tg.RGB[$i+1]+0.0722*$tg.RGB[$i+2]; $n++ } }
    $tot += $s/$n
  }
  return $tot/4.0
}

'=== SHIPPED VEHICLE / BUILDING CAMEOS (the reference look) ==='
$veh = @(
  @('ukr_port_t64',120,96),@('ukr_port_t72',120,96),@('ukr_port_abrams',120,96),
  @('ukr_port_trophy',120,96),@('ukr_port_cmdcenter',120,96),@('ukr_port_shtab',120,96)
)
foreach($v in $veh){
  $t = ReadTgaTop (Join-Path $root ("mod\uk\Art\Textures\" + $v[0] + '.tga'))
  '{0,-26} cornerL = {1,6:N1}' -f $v[0], (Corner $t 0 0 $v[1] $v[2])
}

''
'=== THE NINE SCI CELLS AS THEY WILL SHIP (in-sheet) ==='
$sci = @(
  @('ukr_sci_fpv',311,151),@('ukr_sci_salvage',311,101),@('ukr_sci_fibre',63,151),
  @('ukr_sci_ammo',373,101),@('ukr_sci_armour',435,101),@('ukr_sci_counterbattery',1,151),
  @('ukr_sci_repair2',435,51),@('ukr_upg_mig',125,151),@('ukr_unit_recon',249,151)
)
$sheet = ReadTgaTop (Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga')
foreach($v in $sci){
  '{0,-26} cornerL = {1,6:N1}' -f $v[0], (Corner $sheet $v[1] $v[2] 60 48)
}

''
'=== the SOURCE renders, at their own scale, corner 32px patches ==='
$src = Join-Path $root 'mod\work\round6\sci\src'
$n9 = @('sci-fpv','sci-salvage','sci-fibre','sci-ammo','sci-armour','sci-counterbattery','sci-repair','sci-mig','sci-recon')
foreach($n in $n9){
  $bmp = New-Object System.Drawing.Bitmap((Join-Path $src ($n + '.jpg')))
  $w=$bmp.Width; $h=$bmp.Height
  $s=0.0;$c=0
  foreach($q in @(@(0,0),@(($w-32),0),@(0,($h-32)),@(($w-32),($h-32)))){
    for($yy=0;$yy -lt 32;$yy++){ for($xx=0;$xx -lt 32;$xx++){
      $px=$bmp.GetPixel(($q[0]+$xx),($q[1]+$yy))
      $s += 0.2126*$px.R+0.7152*$px.G+0.0722*$px.B; $c++ } } }
  '{0,-22} cornerL = {1,6:N1}' -f $n, ($s/$c)
  $bmp.Dispose()
}

