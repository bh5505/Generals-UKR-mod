$b=[IO.File]::ReadAllBytes('mod\uk\Art\W3D\UKRL2TANK.w3d')
# walk top-level children of the first HLOD; track current mesh name while descending
$i=0; $curMesh=''; $hits=@()
while($i -lt ($b.Length-8)){
  $id=([int]$b[$i]) -bor ([int]$b[$i+1] -shl 8) -bor ([int]$b[$i+2] -shl 16) -bor ([int]$b[$i+3] -shl 24)
  $raw=([int]$b[$i+4]) -bor ([int]$b[$i+5] -shl 8) -bor ([int]$b[$i+6] -shl 16) -bor ([int]$b[$i+7] -shl 24)
  $kids=(($raw -band 0x80000000) -ne 0); $sz=$raw -band 0x7FFFFFFF
  $base=$id -band 0x7FFFFFFF
  if($sz -lt 0 -or ($i+8+$sz) -gt $b.Length){ break }
  if($base -eq 0x1F){
    $o=$i+8; $nm=''
    for($k=0;$k -lt 16;$k++){ $c=$b[$o+8+$k]; if($c -eq 0){break}; $nm+=[char]$c }
    $curMesh=$nm
  }
  if($base -eq 0x32){
    $o=$i+8; $nm=''
    while($o -lt $b.Length -and $b[$o] -ne 0 -and $nm.Length -lt 128){ $nm+=[char]$b[$o]; $o++ }
    $hits += ("{0} -> {1}" -f $curMesh, $nm)
  }
  if($kids){ $i+=8 } else { $i+=8+$sz }
}
Write-Host "=== mesh -> texture (in file order) ==="
$hits | ForEach-Object { Write-Host ("  " + $_) }
