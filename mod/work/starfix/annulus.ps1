$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }

function Annulus($path,$CX,$CY,$r0,$r1,$label){
  $img=ReadTga $path; $IW=$img.W;$IH=$img.H
  Write-Output "===== $label  annulus r=$r0..$r1 ====="
  # angular gold profile at 1 deg
  $prof = New-Object 'double[]' 360
  for($deg=0;$deg -lt 360;$deg++){
    $rad=$deg*[math]::PI/180.0; $g=0;$t=0
    for($rr=$r0;$rr -le $r1;$rr+=0.5){
      $x=[int][math]::Round($CX+$rr*[math]::Sin($rad)); $y=[int][math]::Round($CY-$rr*[math]::Cos($rad))
      if($x -lt 0 -or $x -ge $IW -or $y -lt 0 -or $y -ge $IH){continue}
      $t++; if(IsGold $img.Px[$y*$IW+$x]){$g++}
    }
    $prof[$deg] = if($t -gt 0){$g/[double]$t}else{0}
  }
  # print as 2 rows of 180
  $s1=''; $s2=''
  for($d=0;$d -lt 180;$d++){ $s1 += if($prof[$d] -ge 0.5){'#'}else{'.'} }
  for($d=180;$d -lt 360;$d++){ $s2 += if($prof[$d] -ge 0.5){'#'}else{'.'} }
  Write-Output ("   0-179  : " + $s1)
  Write-Output ("   180-359: " + $s2)
  # transitions
  $edges=@()
  for($d=1;$d -lt 360;$d++){
    if(($prof[$d] -ge 0.5) -ne ($prof[$d-1] -ge 0.5)){ $edges += $d }
  }
  Write-Output ("   transitions at deg: " + ($edges -join ','))
  Write-Output ("   gold sectors: {0}" -f [int](@($edges | Where-Object { $prof[$_] -ge 0.5 }).Count))
  Write-Output ""
}
# 256: star reach 24.8, ring inner ~35
Annulus (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga') 70.0 54.5 26.5 34.0 'cb_logo'
# 1024: star reach 151.6, ring inner ~ (ring rx 278 at 0.80 rho)=222
Annulus (Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga') 398.5 297.0 156.0 200.0 'factionpage'
