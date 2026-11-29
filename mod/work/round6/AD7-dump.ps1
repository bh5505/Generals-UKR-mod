# AD7-dump.ps1 - ASCII luminance dump of the INSTALLED cell, both row-order interpretations.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$sheetPath = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$b=[System.IO.File]::ReadAllBytes($sheetPath)
$w=[int]$b[12] -bor ([int]$b[13] -shl 8)
$h=[int]$b[14] -bor ([int]$b[15] -shl 8)
$off=18; $div=4
$ramp=' .:-=+*#%@'
$L=311; $T=151; $R=371; $B2=199
$cw=$R-$L; $ch=$B2-$T

foreach($mode in @('TOP','BOTTOM')){
  "=== ukr_sci_fpv, read as $mode ==="
  for($y=0;$y -lt $ch;$y+=2){
    $line=''
    for($x=0;$x -lt $cw;$x++){
      $yy=$T+$y
      $sy = if($mode -eq 'TOP'){ $yy } else { $h-1-$yy }
      $i=$off+(($sy*$w)+($L+$x))*$div
      $lum = 0.2126*$b[$i+2]+0.7152*$b[$i+1]+0.0722*$b[$i]
      $idx=[int][Math]::Floor($lum/255.0*($ramp.Length-1))
      if($idx -lt 0){$idx=0}; if($idx -ge $ramp.Length){$idx=$ramp.Length-1}
      $line += $ramp[$idx]
    }
    '{0,3}|{1}' -f $y,$line
  }
  ''
}
'=== 4-corner luminance of the installed cell (top-down) ==='
foreach($q in @(@(0,0),@(($cw-6),0),@(0,($ch-6)),@(($cw-6),($ch-6)))){
  $s=0.0;$n=0
  for($yy=0;$yy -lt 6;$yy++){ for($xx=0;$xx -lt 6;$xx++){
    $sy=$T+$q[1]+$yy
    $i=$off+(($sy*$w)+($L+$q[0]+$xx))*$div
    $s += 0.2126*$b[$i+2]+0.7152*$b[$i+1]+0.0722*$b[$i]; $n++ } }
  '  corner at ({0,2},{1,2}) L={2,6:N1}' -f $q[0],$q[1],($s/$n)
}
