# audit_all_stars.ps1 - find EVERY five-pointed star across the three candidate carriers.
# Rule: a "star device" is a compact bright-or-gold blob of 120..900 px whose width/height
# ratio is near 1 and which sits inside a dark plate. We report every gold/bright cluster
# >= 60 px with its bbox so nothing is missed.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'

function TgaInfo([string]$p){
  $b=[IO.File]::ReadAllBytes($p)
  @{ B=$b; W=([int]$b[12] -bor ([int]$b[13] -shl 8)); H=([int]$b[14] -bor ([int]$b[15] -shl 8))
     Bpp=[int]$b[16]; Desc=[int]$b[17]; Off=(18+[int]$b[0]); Top=[bool]([int]$b[17] -band 0x20) }
}
function GetPx($t,[int]$x,[int]$y){
  $row = if($t.Top){$y}else{$t.H-1-$y}
  $o=$t.Off+($row*$t.W+$x)*4
  @([int]$t.B[$o+2],[int]$t.B[$o+1],[int]$t.B[$o],[int]$t.B[$o+3])
}
function IsDev($r,$g,$b2){
  $mx=[Math]::Max($r,[Math]::Max($g,$b2));$mn=[Math]::Min($r,[Math]::Min($g,$b2))
  # bright neutral (white/silver)
  if(($mx -ge 150) -and (($mx-$mn) -le 40)) { return $true }
  # gold/brass
  if(($r -gt 120) -and ($g -gt 90) -and ($b2 -lt 140) -and (($r-$b2) -gt 45)) { return $true }
  return $false
}

function ScanStars([string]$path,[string]$label){
  $t=TgaInfo $path
  "$('='*70)"
  "=== $label  $([IO.Path]::GetFileName($path))  $($t.W)x$($t.H) desc=0x{0:X2} ===" -f $t.Desc
  $W=$t.W;$H=$t.H
  $mask=New-Object 'bool[]' ($W*$H)
  for($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){
    $p=GetPx $t $x $y
    if(IsDev $p[0] $p[1] $p[2]){ $mask[$y*$W+$x]=$true }
  }}
  $lab=New-Object 'int[]' ($W*$H); $nc=0; $res=New-Object System.Collections.ArrayList
  for($s=0;$s -lt $mask.Length;$s++){
    if(-not $mask[$s] -or $lab[$s] -ne 0){ continue }
    $nc++; $q=New-Object System.Collections.Generic.Queue[int];$q.Enqueue($s);$lab[$s]=$nc
    $c=0;$X0=$W;$X1=-1;$Y0=$H;$Y1=-1;$sr=0;$sg=0;$sb=0
    while($q.Count -gt 0){
      $i=$q.Dequeue();$c++
      $yy=[int][Math]::Floor($i/$W);$xx=$i-$yy*$W
      $p=GetPx $t $xx $yy; $sr+=$p[0];$sg+=$p[1];$sb+=$p[2]
      if($xx -lt $X0){$X0=$xx};if($xx -gt $X1){$X1=$xx};if($yy -lt $Y0){$Y0=$yy};if($yy -gt $Y1){$Y1=$yy}
      if($xx -gt 0    -and $mask[$i-1] -and $lab[$i-1] -eq 0){$lab[$i-1]=$nc;$q.Enqueue($i-1)}
      if($xx -lt $W-1 -and $mask[$i+1] -and $lab[$i+1] -eq 0){$lab[$i+1]=$nc;$q.Enqueue($i+1)}
      if($yy -gt 0    -and $mask[$i-$W]-and $lab[$i-$W]-eq 0){$lab[$i-$W]=$nc;$q.Enqueue($i-$W)}
      if($yy -lt $H-1 -and $mask[$i+$W]-and $lab[$i+$W]-eq 0){$lab[$i+$W]=$nc;$q.Enqueue($i+$W)}
    }
    if($c -lt 60){ continue }
    $rw=$X1-$X0+1;$rh=$Y1-$Y0+1
    $asp=$rw/[double]$rh
    $fill=$c/[double]($rw*$rh)
    # star heuristic: near-square bbox, 0.30..0.75 fill (5-point star is ~0.45), 12..40 px
    $isStar = ($asp -ge 0.70) -and ($asp -le 1.40) -and ($fill -ge 0.28) -and ($fill -le 0.80) -and ($rw -ge 12) -and ($rw -le 48)
    [void]$res.Add([PSCustomObject]@{
      Px=$c;X0=$X0;Y0=$Y0;RW=$rw;RH=$rh;Asp=[Math]::Round($asp,2);Fill=[Math]::Round($fill,2)
      Mean=("#{0:X2}{1:X2}{2:X2}" -f [int]($sr/$c),[int]($sg/$c),[int]($sb/$c))
      Star=$(if($isStar){'** STAR **'}else{''}) })
  }
  "components >= 60 px: $($res.Count)"
  $res | Where-Object { $_.Star } | Sort-Object Px -Descending | Format-Table Px,RW,RH,Asp,Fill,X0,Y0,Mean,Star -AutoSize
  $nstar=($res | Where-Object { $_.Star }).Count
  "  -> $nstar candidate star(s)"
}

ScanStars (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_small.tga') 'COMMAND BAR BUTTONS'
ScanStars (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga')  'COMMAND BAR LOGO'
