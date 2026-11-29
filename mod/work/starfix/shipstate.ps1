$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function GoldCount($img){
  $n=0
  for($i=0;$i -lt $img.Px.Length;$i++){
    $p=$img.Px[$i];$r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
    if($r -gt 130 -and $g -gt 100 -and $b -lt 135 -and ($r-$b) -gt 60){ $n++ }
  }
  return $n
}
function Comps($img){
  $W=$img.W;$H=$img.H
  $m=New-Object 'bool[]' ($W*$H)
  for($i=0;$i -lt $img.Px.Length;$i++){
    $p=$img.Px[$i];$r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
    if($r -gt 130 -and $g -gt 100 -and $b -lt 135 -and ($r-$b) -gt 60){ $m[$i]=$true }
  }
  $lab=New-Object 'int[]' ($W*$H);$nc=0;$sizes=@()
  for($s=0;$s -lt $m.Length;$s++){
    if(-not $m[$s] -or $lab[$s] -ne 0){continue}
    $nc++;$q=New-Object System.Collections.Generic.Queue[int];$q.Enqueue($s);$lab[$s]=$nc;$c=0
    while($q.Count -gt 0){
      $i=$q.Dequeue();$c++;$y=[int][math]::Floor($i/$W);$x=$i-$y*$W
      if($x -gt 0 -and $m[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
      if($x -lt $W-1 -and $m[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
      if($y -gt 0 -and $m[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
      if($y -lt $H-1 -and $m[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
    }
    $sizes += $c
  }
  return (($sizes|Sort-Object -Descending|Select-Object -First 6) -join ',')
}
Write-Output "file                                            size        desc  goldpx  top components"
foreach($f in @(
  'mod\uk\Art\Textures\ukr_cb_logo.tga',
  'mod\work\starfix\ukr_cb_logo.orig.tga',
  'mod\uk\Art\Textures\ukr_ui_factionpage.tga',
  'mod\work\starfix\ukr_ui_factionpage.orig.tga'
)){
  $p=Join-Path $ROOT $f
  $b=[System.IO.File]::ReadAllBytes($p)
  $img=ReadTga $p
  Write-Output ("{0,-46} {1,4}x{2,-4} 0x{3:X2}  {4,6}  {5}" -f (Split-Path $f -Leaf),$img.W,$img.H,$b[17],(GoldCount $img),(Comps $img))
}
