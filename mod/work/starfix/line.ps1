$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\t56\ukr_cb_logo.orig.tga')
$IW=$o.W
Write-Output "row scan across the blue field, looking for a stray line (x 30..110)"
foreach($y in 54,55,56,57,58,59,60){
  $so=''; $sn=''
  for($x=30;$x -le 110;$x++){
    $p=$o.Px[$y*$IW+$x]; $q=$n.Px[$y*$IW+$x]
    $ro=($p -shr 16)-band 0xFF;$go=($p -shr 8)-band 0xFF;$bo=$p-band 0xFF
    $rn=($q -shr 16)-band 0xFF;$gn=($q -shr 8)-band 0xFF;$bn=$q-band 0xFF
    $lo=0.299*$ro+0.587*$go+0.114*$bo
    $ln=0.299*$rn+0.587*$gn+0.114*$bn
    $so += if($lo -gt 120){'#'} elseif($lo -gt 70){'o'} else {'.'}
    $sn += if($ln -gt 120){'#'} elseif($ln -gt 70){'o'} else {'.'}
  }
  Write-Output ("y={0,3} ORIG {1}" -f $y,$so)
  Write-Output ("      NEW  {0}" -f $sn)
}
