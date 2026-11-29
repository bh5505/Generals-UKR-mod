$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGoldPx([int]$p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 110)-and($g -gt 80)-and($b -lt 150)-and(($r-$b) -gt 50)-and($r -ge $g)) }

foreach($f in @('mod\work\starfix\ukr_cb_logo.orig.tga','mod\work\starfix\ukr_ui_factionpage.orig.tga')){
  $img=ReadTga (Join-Path $ROOT $f)
  $W=$img.W;$H=$img.H
  $mask=New-Object 'bool[]' ($W*$H)
  for($i=0;$i -lt $img.Px.Length;$i++){ $mask[$i]=IsGoldPx $img.Px[$i] }
  # find the known star component by seeding at its centroid
  $seedX = if($W -eq 256){ 66 } else { 380 }
  $seedY = if($W -eq 256){ 52 } else { 300 }
  # walk to nearest gold
  $found=-1
  for($r=0;$r -lt 60 -and $found -lt 0;$r++){
    for($dx=-$r;$dx -le $r -and $found -lt 0;$dx++){
      for($dy=-$r;$dy -le $r -and $found -lt 0;$dy++){
        $x=$seedX+$dx;$y=$seedY+$dy
        if($x -ge 0 -and $x -lt $W -and $y -ge 0 -and $y -lt $H -and $mask[$y*$W+$x]){ $found=$y*$W+$x }
      }
    }
  }
  if($found -lt 0){ Write-Output "$f : no gold near seed"; continue }
  # flood
  $lab=New-Object 'int[]' ($W*$H)
  $q=New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($found); $lab[$found]=1
  $n=0;$x0=$W;$x1=-1;$y0=$H;$y1=-1
  while($q.Count -gt 0){
    $i=$q.Dequeue();$n++;$y=[int][math]::Floor($i/$W);$x=$i-$y*$W
    if($x -lt $x0){$x0=$x};if($x -gt $x1){$x1=$x};if($y -lt $y0){$y0=$y};if($y -gt $y1){$y1=$y}
    if($x -gt 0 -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=1;$q.Enqueue($i-1)}
    if($x -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=1;$q.Enqueue($i+1)}
    if($y -gt 0 -and $mask[$i-$W] -and $lab[$i-$W] -eq 0){$lab[$i-$W]=1;$q.Enqueue($i-$W)}
    if($y -lt $H-1 -and $mask[$i+$W] -and $lab[$i+$W] -eq 0){$lab[$i+$W]=1;$q.Enqueue($i+$W)}
  }
  $rw=$x1-$x0+1;$rh=$y1-$y0+1
  Write-Output ("{0}" -f (Split-Path $f -Leaf))
  Write-Output ("  component: {0}px bbox {1}x{2} fill={3:N3} aspect={4:N2}" -f $n,$rw,$rh,($n/[double]($rw*$rh)),($rw/[double]$rh))
  if(($n/[double]($rw*$rh)) -lt 0.30){ Write-Output "  >>> REJECTED by fill<0.30 gate" }
}
