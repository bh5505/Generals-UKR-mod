# AD7-edgedens.ps1 - calibrate the EMPTINESS test that Check-PlaceholderArt is missing.
# A real icon has edges. A smooth backdrop gradient has none. Measure both.
# NOTE: never index a 2-D .NET array inside a method argument in PS 5.1 - it parses badly.
# Always pull the value into a scalar local first.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$b=[System.IO.File]::ReadAllBytes($sheet)
$w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
$div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18

function CellLum($Left,$TopP,$Right,$Bot){
  $cw=$Right-$Left; $ch=$Bot-$TopP
  $L=New-Object 'double[,]' $cw,$ch
  for($y=0;$y -lt $ch;$y++){
    $yy=$TopP+$y
    $sy= if($top){$yy}else{$h-1-$yy}
    for($x=0;$x -lt $cw;$x++){
      $i=$off+(($sy*$w)+($Left+$x))*$div
      $L[$x,$y] = 0.2126*$b[$i+2] + 0.7152*$b[$i+1] + 0.0722*$b[$i]
    }
  }
  return ,@($L,$cw,$ch)
}

function EdgeDensity($Left,$TopP,$Right,$Bot){
  $r = CellLum $Left $TopP $Right $Bot
  $L=$r[0]; $cw=$r[1]; $ch=$r[2]
  $s=0.0; $n=0
  for($y=0;$y -lt ($ch-1);$y++){
    for($x=0;$x -lt ($cw-1);$x++){
      $v00=$L[$x,$y]
      $v10=$L[($x+1),$y]
      $v01=$L[$x,($y+1)]
      $gx=[Math]::Abs($v10-$v00)
      $gy=[Math]::Abs($v01-$v00)
      $t=$gx*$gx+$gy*$gy
      $s += [Math]::Sqrt($t); $n++
    }
  }
  return $s/$n
}

function SubjectFraction($Left,$TopP,$Right,$Bot){
  $r = CellLum $Left $TopP $Right $Bot
  $L=$r[0]; $cw=$r[1]; $ch=$r[2]
  $med=New-Object 'double[]' $cw
  for($x=0;$x -lt $cw;$x++){
    $col=New-Object 'double[]' $ch
    for($y=0;$y -lt $ch;$y++){ $col[$y]=$L[$x,$y] }
    $sorted = $col | Sort-Object
    $med[$x]=$sorted[[int]($ch/2)]
  }
  $cnt=0; $tot=0
  for($y=0;$y -lt $ch;$y++){
    for($x=0;$x -lt $cw;$x++){
      $v=$L[$x,$y]
      $d=[Math]::Abs($v-$med[$x])
      if($d -gt 12){ $cnt++ }
      $tot++
    }
  }
  return 100.0*$cnt/$tot
}

$lines=[System.IO.File]::ReadAllLines($ini,[System.Text.Encoding]::UTF8)
$cur=$null; $cells=@()
for($i=0;$i -lt $lines.Count;$i++){
  if($lines[$i] -match '^\s*MappedImage\s+(\S+)'){ $cur=@{N=$matches[1];L=0;T=0;R=0;B=0;Tex=''} }
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){ $cur.Tex=$matches[1] }
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){ $cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4] }
    if($lines[$i] -match '^\s*End\s*$'){ if($cur.Tex -eq 'ukr_ui_sci60.tga'){ $cells+=[pscustomobject]$cur }; $cur=$null } } }

'=== EDGE DENSITY / SUBJECT FRACTION per cell ==='
'{0,-26} {1,8} {2,10}' -f 'cell','edge','subject%'
$res=@()
foreach($c in $cells){
  $e = EdgeDensity $c.L $c.T $c.R $c.B
  $sf = SubjectFraction $c.L $c.T $c.R $c.B
  $res += [pscustomobject]@{ N=$c.N; E=$e; SF=$sf }
  '{0,-26} {1,8:N2} {2,9:N1}%' -f $c.N, $e, $sf
}
''
'=== SEPARATION ==='
$sorted = $res | Sort-Object SF
'  lowest subject% (these are the empty ones):'
$sorted | Select-Object -First 11 | ForEach-Object { '    {0,-26} edge={1,6:N2} subject={2,5:N1}%' -f $_.N,$_.E,$_.SF }
'  highest subject% (real art):'
$sorted | Select-Object -Last 6 | ForEach-Object { '    {0,-26} edge={1,6:N2} subject={2,5:N1}%' -f $_.N,$_.E,$_.SF }
''
$empty = $res | Where-Object { $_.N -eq 'ukr_sci_fpv' } | Select-Object -First 1
$real  = $res | Where-Object { $_.N -eq 'ukr_sci_recon' } | Select-Object -First 1
'  EMPTY (ukr_sci_fpv)   : edge={0:N2} subject={1:N1}%' -f $empty.E, $empty.SF
'  REAL  (ukr_sci_recon) : edge={0:N2} subject={1:N1}%' -f $real.E, $real.SF
