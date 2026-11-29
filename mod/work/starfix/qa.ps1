$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')


$origP = Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga'
$newP  = Join-Path $ROOT 'mod\work\starfix\t56\ukr_cb_logo.orig.tga'
$o = ReadTga $origP
$n = ReadTga $newP
$IW=$o.W

# device bbox and shadow reach (from the run: bbox 46,35 49x38, grow <= 33.8 around 70,55.4)
$CX=70.0; $CY=55.43; $REC=34.0

# count DARK residue inside the disc, inside the rebuilt region, excluding the glyph outline
function IsDark($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return ((0.299*$r+0.587*$g+0.114*$b) -lt 80) }

# The glyph's own rim is deliberate. Detect it as dark pixels within 2px of a gold pixel
# that is part of the NEW glyph (gold in new, not gold in orig).
function IsGoldP($p){ $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) }

$newGlyph = New-Object 'bool[]' ($IW*$o.H)
for($i=0;$i -lt $newGlyph.Length;$i++){ if((IsGoldP $n.Px[$i]) -and -not (IsGoldP $o.Px[$i])){ $newGlyph[$i]=$true } }

# dark residue = dark in NEW, and not within 2px of new glyph gold, inside the rebuild radius
$residue=0
for($y=0;$y -lt $o.H;$y++){ for($x=0;$x -lt $IW;$x++){
  $i=$y*$IW+$x
  $d=[math]::Sqrt([math]::Pow($x-$CX,2)+[math]::Pow($y-$CY,2))
  if($d -gt $REC) { continue }
  if(-not (IsDark $n.Px[$i])) { continue }
  # near glyph?
  $near=$false
  for($dy=-2;$dy -le 2 -and -not $near;$dy++){ for($dx=-2;$dx -le 2;$dx++){
    $xx=$x+$dx;$yy=$y+$dy
    if($xx -lt 0 -or $xx -ge $IW -or $yy -lt 0 -or $yy -ge $o.H){continue}
    if($newGlyph[$yy*$IW+$xx]){$near=$true;break}
  }}
  if(-not $near){ $residue++ }
}}
Write-Output ("dark residue inside the rebuilt area (excl. the new glyph's own rim): $residue px")

# row uniformity: within the rebuilt area, how far does each filled row deviate from its
# modal field colour? (the design is flat along a row, so any deviation is an artifact)
$dev=0; $rowsWithDev=0
for($y=0;$y -lt $o.H;$y++){
  $vals=@{}
  $rowPx=@()
  for($x=0;$x -lt $IW;$x++){
    $i=$y*$IW+$x
    $d=[math]::Sqrt([math]::Pow($x-$CX,2)+[math]::Pow($y-$CY,2))
    if($d -gt $REC){continue}
    if($newGlyph[$i]){continue}
    $p=$n.Px[$i]
    if(IsDark $p){continue}   # rim already excluded above
    $r=($p -shr 16)-band 0xFF;$g=($p -shr 8)-band 0xFF;$b=$p-band 0xFF
    $k="$([int]($r/16)),$([int]($g/16)),$([int]($b/16))"
    if($vals.ContainsKey($k)){$vals[$k]++}else{$vals[$k]=1}
    $rowPx += @{K=$k}
  }
  if($vals.Count -gt 1){
    $maxc=($vals.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1).Value
    if($maxc -lt $rowPx.Count){ $rowsWithDev++; $dev += ($rowPx.Count-$maxc) }
  }
}
Write-Output ("rows with non-uniform fill: $rowsWithDev ; off-modal pixels: $dev")

# alpha
$amin=255;$az=0
for($i=0;$i -lt $n.Px.Length;$i++){ $a=($n.Px[$i] -shr 24)-band 0xFF; if($a -lt $amin){$amin=$a}; if($a -eq 0){$az++} }
Write-Output ("alpha min=$amin zero=$az")

# header preservation
$bo=[System.IO.File]::ReadAllBytes($origP); $bn=[System.IO.File]::ReadAllBytes($newP)
Write-Output ("header orig desc=0x{0:X2} bpp={1} type={2} size={3}" -f $bo[17],$bo[16],$bo[2],$bo.Length)
Write-Output ("header new  desc=0x{0:X2} bpp={1} type={2} size={3}" -f $bn[17],$bn[16],$bn[2],$bn.Length)
$hdrSame=$true; for($i=0;$i -lt 18;$i++){ if($bo[$i] -ne $bn[$i]){ $hdrSame=$false } }
Write-Output ("18-byte header identical: $hdrSame")

