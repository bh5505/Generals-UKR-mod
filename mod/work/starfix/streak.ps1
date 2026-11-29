$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\fp\ukr_ui_factionpage.orig.tga')
$IW=$o.W

# find rows with many changed pixels that are NOT glyph gold and show a light/dark step
Write-Output "=== rows in the lower gold field: compare per-row mean of changed px vs neighbours ==="
for($y=380;$y -le 460;$y+=4){
  $s=''
  for($x=250;$x -le 550;$x+=8){
    $i=$y*$IW+$x
    $p=$n.Px[$i]
    $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
    $L=[int](0.299*$r+0.587*$g+0.114*$b)
    $s += if($L -gt 190){'@'} elseif($L -gt 170){'#'} elseif($L -gt 150){'+'} elseif($L -gt 120){'o'} elseif($L -gt 80){':'} else {'.'}
  }
  Write-Output ("y={0,3} NEW  {1}" -f $y,$s)
  $s2=''
  for($x=250;$x -le 550;$x+=8){
    $p=$o.Px[$y*$IW+$x]
    $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
    $L=[int](0.299*$r+0.587*$g+0.114*$b)
    $s2 += if($L -gt 190){'@'} elseif($L -gt 170){'#'} elseif($L -gt 150){'+'} elseif($L -gt 120){'o'} elseif($L -gt 80){':'} else {'.'}
  }
  Write-Output ("      ORIG {0}" -f $s2)
}
