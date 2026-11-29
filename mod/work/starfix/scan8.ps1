$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$img = ReadTga "$w\mod\uk\Art\Textures\ukr_cb_logo.tga"
$W = $img.W; $H = $img.H; $px = $img.Px

$step = 4
Write-Output "--- cb_logo family map, 1 char = ${step}x${step} px ---"
Write-Output "  K=pure black  G=gold  B=blue  N=neutral grey  O=olive/warm dark  W=light"
for ($y=0;$y -lt $H;$y+=$step){
  $sb=New-Object System.Text.StringBuilder
  for ($x=0;$x -lt $W;$x+=$step){
    $rS=0;$gS=0;$bS=0;$t=0
    for($yy=$y;$yy -lt [math]::Min($y+$step,$H);$yy++){
      for($xx=$x;$xx -lt [math]::Min($x+$step,$W);$xx++){
        $p=$px[$yy*$W+$xx]
        $rS += ($p -shr 16) -band 0xFF; $gS += ($p -shr 8) -band 0xFF; $bS += $p -band 0xFF; $t++
      }
    }
    $r=[int]($rS/$t); $g=[int]($gS/$t); $b=[int]($bS/$t)
    $ch='?'
    if ($r -eq 0 -and $g -eq 0 -and $b -eq 0) { $ch='K' }
    elseif (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { $ch='G' }
    elseif ((($b - $r) -gt 25) -and ($b -gt 55)) { $ch='B' }
    else {
      $mx=[math]::Max($r,[math]::Max($g,$b)); $mn=[math]::Min($r,[math]::Min($g,$b))
      if ($mx -gt 200) { $ch='W' }
      elseif (($mx-$mn) -lt 25) { $ch='N' }
      else { $ch='O' }
    }
    [void]$sb.Append($ch)
  }
  Write-Output ("{0,4}|{1}" -f $y,$sb.ToString())
}
