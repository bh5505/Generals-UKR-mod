# audit_star.ps1 - numeric audit of the shipped Command Bar logo texture.
# Answers: where is the star, what colour is it, how many px, and what does the
# rest of the roundel look like. No image is read into context.
$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'

function TgaInfo([string]$p){
  $b=[IO.File]::ReadAllBytes($p)
  @{ B=$b; W=([int]$b[12] -bor ([int]$b[13] -shl 8)); H=([int]$b[14] -bor ([int]$b[15] -shl 8))
     Bpp=[int]$b[16]; Desc=[int]$b[17]; Off=(18+[int]$b[0]); Top=[bool]([int]$b[17] -band 0x20) }
}
function Px($t,[int]$x,[int]$y){
  $row = if($t.Top){$y}else{$t.H-1-$y}
  $o=$t.Off+($row*$t.W+$x)*4
  @{ R=[int]$t.B[$o+2]; G=[int]$t.B[$o+1]; B=[int]$t.B[$o]; A=[int]$t.B[$o+3] }
}

$f = Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga'
$t = TgaInfo $f
"=== ukr_cb_logo.tga  $($t.W)x$($t.H) desc=0x{0:X2} topDown={1} ===" -f $t.Desc,$t.Top

# ---- histogram of coarse colour buckets over the whole file ----
$buck = @{}
$whitePts = New-Object System.Collections.ArrayList
for($y=0;$y -lt $t.H;$y++){
  for($x=0;$x -lt $t.W;$x++){
    $p = Px $t $x $y
    if($p.A -lt 8){ continue }
    $r=$p.R; $g=$p.G; $b2=$p.B
    $mx=[Math]::Max($r,[Math]::Max($g,$b2)); $mn=[Math]::Min($r,[Math]::Min($g,$b2))
    $isWhite = ($mn -ge 175)
    $key = if($isWhite){'WHITE'} else {
      $k=[string]([int]($r/24))+','+[string]([int]($g/24))+','+[string]([int]($b2/24))
      $k }
    if($buck.ContainsKey($key)){$buck[$key]=$buck[$key]+1}else{$buck[$key]=1}
    if($isWhite){ [void]$whitePts.Add(@($x,$y)) }
  }
}
"--- top colour buckets (quantised /24) ---"
$buck.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 14 | ForEach-Object { "{0,-12} {1,7}" -f $_.Key,$_.Value }

# ---- white pixel bbox ----
if($whitePts.Count -gt 0){
  $xs=$whitePts | ForEach-Object { $_[0] }; $ys=$whitePts | ForEach-Object { $_[1] }
  $x0=($xs|Measure-Object -Minimum).Minimum; $x1=($xs|Measure-Object -Maximum).Maximum
  $y0=($ys|Measure-Object -Minimum).Minimum; $y1=($ys|Measure-Object -Maximum).Maximum
  "--- WHITE: $($whitePts.Count) px  bbox ${x0},${y0} .. ${x1},${y1}  (${x1}-${x0}+1)x(${y1}-${y0}+1) ---"
  $cx=($x0+$x1)/2.0; $cy=($y0+$y1)/2.0
  "    centroid of bbox: ({0:N1},{1:N1})" -f $cx,$cy
  # per-row white run widths -> distinguishes a star from text
  "    row widths (top 12 rows with white):"
  $byrow=@{}
  foreach($pt in $whitePts){ $yy=$pt[1]; if($byrow.ContainsKey($yy)){$byrow[$yy]=$byrow[$yy]+1}else{$byrow[$yy]=1} }
  $byrow.GetEnumerator() | Sort-Object Name | Select-Object -First 12 | ForEach-Object { "      y={0,4}  {1,4} px" -f $_.Name,$_.Value }
}
