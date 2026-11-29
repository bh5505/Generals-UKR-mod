# A16_CellStats.ps1 - per-cell luminance STRUCTURE of a UI sheet.
#
# WHY: A16_ProbeDense proved every rect contains pixels over the sum(RGB)>60 bar, and alpha is 100%
# opaque. Neither proves the cell does not READ as black in game. A cell painted a flat (12,14,26)
# field passes both bars and still looks like an empty black tile. So measure what the eye measures:
# mean luminance, peak luminance, and variance. Low peak + low variance = black tile.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$CellW=60,[int]$CellH=48,[int]$PitchX=62,[int]$PitchY=50,
  [int]$MinPeak=0
)
$ErrorActionPreference='Stop'
$b=[System.IO.File]::ReadAllBytes($Path)
$idLen=$b[0];$type=$b[2];$bpp=$b[16];$desc=$b[17]
$w=[int]$b[12]+([int]$b[13] -shl 8);$h=[int]$b[14]+([int]$b[15] -shl 8)
if($bpp -ne 32 -or $type -ne 2){throw "not 32bpp uncompressed TGA"}
$start=18+$idLen
$topDown=(($desc -band 0x20) -ne 0)

$cols=[Math]::Floor(($w+2)/$PitchX)
$rows=[Math]::Floor(($h+2)/$PitchY)

"file: $(Split-Path $Path -Leaf) ${w}x${h}  grid ${cols}x${rows}"
'{0,-4} {1,-4} {2,8} {3,8} {4,8} {5,8} {6,8} {7,7}  {8}' -f 'r','c','meanLum','sdLum','p90','peak','%>80','%>140','verdict'
'-'*82

$cells=@()
for($r=0;$r -lt $rows;$r++){
  for($c=0;$c -lt $cols;$c++){
    $n=0;$sum=0.0;$sum2=0.0;$peak=0;$above80=0;$above140=0
    $lums = New-Object System.Collections.Generic.List[int]
    for($y=0;$y -lt $CellH;$y++){
      $yy=$r*$PitchY+$y
      if($yy -ge $h){continue}
      $row=if($topDown){$yy}else{$h-1-$yy}
      for($x=0;$x -lt $CellW;$x++){
        $xx=$c*$PitchX+$x
        if($xx -ge $w){continue}
        $o=$start+($row*$w+$xx)*4
        if($o+3 -ge $b.Length){continue}
        $bb=[int]$b[$o];$gg=[int]$b[$o+1];$rr=[int]$b[$o+2]
        # Rec.601 luma, alpha-weighted: a transparent pixel shows the panel behind, i.e. black
        $a=[int]$b[$o+3]
        $l=[int]((0.299*$rr+0.587*$gg+0.114*$bb)*$a/255.0)
        $lums.Add($l)
        $n++;$sum+=$l;$sum2+=[double]$l*$l
        if($l -gt $peak){$peak=$l}
        if($l -gt 80){$above80++}
        if($l -gt 140){$above140++}
      }
    }
    if($n -eq 0){continue}
    $mean=$sum/$n
    $sd=[Math]::Sqrt([Math]::Max(0,($sum2/$n)-($mean*$mean)))
    $sorted=$lums | Sort-Object
    $p90=$sorted[[int](($n-1)*0.90)]
    $pct80=[int]($above80*100/$n); $pct140=[int]($above140*100/$n)

    $verdict=''
    if($peak -lt 70){$verdict='BLACK - nothing bright at all'}
    elseif($mean -lt 30 -and $sd -lt 12){$verdict='FLAT DARK - uniform, reads black'}
    elseif($mean -lt 40){$verdict='very dark'}
    $cells += [pscustomobject]@{R=$r;C=$c;X=($c*$PitchX+1);Y=($r*$PitchY+1);Mean=[int]$mean;Sd=[int]$sd;P90=$p90;Peak=$peak;P80=$pct80;P140=$pct140;Verdict=$verdict}
  }
}

$cells | Sort-Object Mean | ForEach-Object {
  '{0,-4} {1,-4} {2,8} {3,8} {4,8} {5,8} {6,7} {7,7}  {8}' -f $_.R,$_.C,$_.Mean,$_.Sd,$_.P90,$_.Peak,$_.P80,$_.P140,$_.Verdict
}
''
$bad=@($cells | Where-Object { $_.Peak -lt 70 -or ($_.Mean -lt 30 -and $_.Sd -lt 12) })
"cells scanned   : $($cells.Count)"
"black/flat-dark : $($bad.Count)"
if($bad.Count){ ''; 'BLACK CELLS:'; $bad | ForEach-Object { '  r{0} c{1}  atlas x={2} y={3}  meanLum={4} peak={5}' -f $_.R,$_.C,$_.X,$_.Y,$_.Mean,$_.Peak } }
''
"sheet mean lum : $([int](($cells | Measure-Object Mean -Average).Average))"
"sheet min peak : $(($cells | Measure-Object Peak -Minimum).Minimum)"
