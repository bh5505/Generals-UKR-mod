# probe_factionpage.ps1 - locate the roundel + star in ukr_ui_factionpage.tga
# Cell is Coords 0,0..799,599 of a 1024 sheet.
$ErrorActionPreference='Stop'
$p='C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_factionpage.tga'
$bytes=[IO.File]::ReadAllBytes($p)
$W=([int]$bytes[12] -bor ([int]$bytes[13] -shl 8)); $H=([int]$bytes[14] -bor ([int]$bytes[15] -shl 8))
$off=18+[int]$bytes[0]; $top=[bool]([int]$bytes[17] -band 0x20)
function PxRGB([int]$x,[int]$y){
  $row=if($top){$y}else{$H-1-$y}
  $o=$off+($row*$W+$x)*4
  @([int]$bytes[$o+2],[int]$bytes[$o+1],[int]$bytes[$o],[int]$bytes[$o+3])
}
# 10x10 mean grid over the 0..799 x 0..599 cell to find the roundel
"=== mean RGB grid over factionpage cell (80 px cells) ==="
for($y=0;$y -lt 600;$y+=60){
  $line="y{0,3} " -f $y
  for($x=0;$x -lt 800;$x+=80){
    $sr=0;$sg=0;$sb=0;$n=0
    for($yy=$y;$yy -lt [Math]::Min($y+60,600);$yy+=4){
      for($xx=$x;$xx -lt [Math]::Min($x+80,800);$xx+=4){
        $c=PxRGB $xx $yy; $sr+=$c[0];$sg+=$c[1];$sb+=$c[2];$n++
      }}
    $line += ("{0,3}/{1,3}/{2,3} " -f [int]($sr/$n),[int]($sg/$n),[int]($sb/$n))
  }
  $line
}
