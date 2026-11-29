$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')
function IsGold($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }
$img = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$IW=$img.W
# scan a horizontal line through the star's left arm (y=49) and right arm
Write-Output "=== horizontal scan y=49 across the star (x 38..102) ==="
foreach($y in 45,49,53,58,64,70){
  $s=''
  for($x=38;$x -le 102;$x++){
    $p=$img.Px[$y*$IW+$x]
    $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
    if(IsGold $p){ $s+='#' }
    elseif($b -gt $r+20){ $s+='B' }      # blue field
    elseif($r -lt 70 -and $g -lt 70){ $s+='.' }  # dark outline / shadow
    else { $s+='o' }                      # other
  }
  Write-Output ("y={0,2} {1}" -f $y,$s)
}
Write-Output ""
Write-Output "=== dark-line colour samples (darkest pixels adjacent to gold) ==="
$c=@{}
for($y=30;$y -le 80;$y++){ for($x=40;$x -le 100;$x++){
  $p=$img.Px[$y*$IW+$x]
  if(IsGold $p){continue}
  $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  # dark = low overall
  if($r -lt 60 -and $g -lt 60){
    # must be adjacent to gold
    $adj=$false
    foreach($dy in -1,0,1){foreach($dx in -1,0,1){
      $xx=$x+$dx;$yy=$y+$dy
      if($xx -lt 0 -or $xx -ge $IW -or $yy -lt 0 -or $yy -ge $img.H){continue}
      if(IsGold $img.Px[$yy*$IW+$xx]){$adj=$true}
    }}
    if($adj){ $k="{0},{1},{2}" -f $r,$g,$b; if($c.ContainsKey($k)){$c[$k]++}else{$c[$k]=1} }
  }
}}
$c.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 8 | ForEach-Object { "{0,-14}{1,5}" -f $_.Key,$_.Value }

Write-Output ""
Write-Output "=== outline THICKNESS: vertical scan through star top point (x=70, y 20..40) ==="
foreach($x in 64,70,76){
  $s=''
  for($y=20;$y -le 44;$y++){
    $p=$img.Px[$y*$IW+$x]
    if(IsGold $p){$s+='#'} else {
      $r=($p -shr 16)-band 0xFF;$b=$p-band 0xFF
      if($b -gt $r+20){$s+='B'} elseif($r -lt 70){$s+='.'} else {$s+='o'}
    }
  }
  Write-Output ("x={0,2} y20..44: {1}" -f $x,$s)
}

