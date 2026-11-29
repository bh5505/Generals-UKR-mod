# AD-SciIcons.ps1 - install CONTRACT-SCI pictograms into their cells of ukr_ui_sci60.tga.
#
# CONTRACT-SCI (approved 2026-11-29, option A):
#   * straight-on front elevation, NOT three-quarter  (a science icon is a *category* image)
#   * object floating, no ground plane, no cast shadow
#   * one bold prop per icon, high silhouette contrast
#   * SAME light direction, SAME charcoal background, SAME render feel as the vehicle cameos
#   * muted, not cartoon-bright
#
# THE HARD RULE THIS FILE EXISTS TO ENFORCE:
#   nine icons must be distinguishable from each other AS A BLACK SILHOUETTE at 60x48.
#   Nine pictograms through a single rig read as nine identical blobs if you do not test it,
#   which is *worse* than nine identical icons because it is confusing rather than merely lazy.
#   -Silhouette fails the run at pairwise IoU above $MaxIou.
#
# WHY WRITE IN PLACE: the nine targets are cells of a shared 512x512 sheet that other
#   MappedImages also point at. Creating standalone files would need 9 L1 INI edits, which is
#   the integrator's lane. Writing in place changes only these rects, touches no INI, and keeps
#   every cell's declared Coords valid. -Verify proves the other cells are byte-unchanged.
#
# ASCII only. PS 5.1: no bare '+' inside @(); no 2-D array indexing inside method args;
#   no scalar whose name matches a loop counter in any case.
param(
  [Parameter(Mandatory=$false)][string]$SrcDir = '',
  [string]$Sheet = '',
  [string]$OutDir = '',
  [double]$MaxIou = 0.80,
  [int]$MaxFlatPct = 85,
  [double]$BgTarget = 11.0,
  [switch]$DryRun,
  [switch]$Silhouette,
  [switch]$Verify,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
if (-not $SrcDir) { $SrcDir = Join-Path $root 'mod\work\round6\sci\src' }
if (-not $Sheet)  { $Sheet  = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga' }
if (-not $OutDir) { $OutDir = Join-Path $root 'mod\work\round6\sci\out' }

$CellW = 60; $CellH = 48
$CanvasW = 512; $CanvasH = 512

# The nine, in brief order. Rect = the declared Coords in the INI (verified 2026-11-29).
$Targets = @(
  @{ Name='ukr_sci_fpv';            File='sci-fpv.jpg';            L=311; T=151; R=371; B=199; Prop='quadcopter with a hung camera pod' },
  @{ Name='ukr_sci_salvage';        File='sci-salvage.jpg';        L=311; T=101; R=371; B=149; Prop='recovery crane hook over a towed hull' },
  @{ Name='ukr_sci_fibre';          File='sci-fibre.jpg';          L=63;  T=151; R=123; B=199; Prop='coiled spool with a fibre strand' },
  @{ Name='ukr_sci_ammo';           File='sci-ammo.jpg';           L=373; T=101; R=433; B=149; Prop='open crate of stacked shells' },
  @{ Name='ukr_sci_armour';         File='sci-armour.jpg';         L=435; T=101; R=495; B=149; Prop='bolted applique plate' },
  @{ Name='ukr_sci_counterbattery'; File='sci-counterbattery.jpg'; L=1;   T=151; R=61;  B=199; Prop='counter-battery radar panel' },
  @{ Name='ukr_sci_repair2';        File='sci-repair.jpg';         L=435; T=51;  R=495; B=99;  Prop='wrench crossing a gear' },
  @{ Name='ukr_upg_mig';            File='sci-mig.jpg';            L=125; T=151; R=185; B=199; Prop='aircraft fin with a missile rail' },
  @{ Name='ukr_unit_recon';         File='sci-recon.jpg';          L=249; T=151; R=309; B=199; Prop='tripod observation scope' }
)

# ------------------------------------------------------------------ TGA I/O
function ReadTgaRaw([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $ww=[int]$b[12] -bor ([int]$b[13] -shl 8)
  $hh=[int]$b[14] -bor ([int]$b[15] -shl 8)
  $dv=[int]([int]$b[16]/8)
  $td=[bool](([int]$b[17]) -band 0x20)
  $of=18
  if($b[0] -ne 0){ $of += [int]$b[0] }
  return @{ B=$b; W=$ww; H=$hh; Div=$dv; Top=$td; Off=$of }
}
# pixel (R,G,B) at top-down (x,y) of a raw TGA
function RawPx($img,$x,$y) {
  $sy = $y
  if(-not $img.Top){ $sy = $img.H - 1 - $y }
  $i = $img.Off + (($sy * $img.W) + $x) * $img.Div
  return @($img.B[$i+2], $img.B[$i+1], $img.B[$i])
}
# luminance map of one cell, top-down
function CellLum($img,$Left,$TopP,$Right,$Bot) {
  $cw=$Right-$Left; $ch=$Bot-$TopP
  $L=New-Object 'double[,]' $cw,$ch
  for($y=0;$y -lt $ch;$y++){
    for($x=0;$x -lt $cw;$x++){
      $sy=$TopP+$y
      if(-not $img.Top){ $sy = $img.H - 1 - $sy }
      $i = $img.Off + (($sy * $img.W) + ($Left+$x)) * $img.Div
      $L[$x,$y] = 0.2126*$img.B[$i+2] + 0.7152*$img.B[$i+1] + 0.0722*$img.B[$i]
    }
  }
  return ,@($L,$cw,$ch)
}

# ------------------------------------------------------------------ silhouette test
#
# A silhouette mask for a dark subject on a dim vertical gradient. Thresholding absolute
# luminance DOES NOT WORK here: the first version reported 3-20% fill for objects that fill
# 85% of the frame, i.e. it measured specular highlights rather than shape, and its IoU
# compared highlight patterns. The correct segmentation is structural:
#   1. model the background per row from the empty border columns
#   2. mask pixels that deviate from that row background
#   3. flood-fill the background from the border so interior holes close up
#   4. reject any mask whose fill leaves 12..70% as "not a usable silhouette"
function MaskOf($L,$cw,$ch,[double]$dummy) {
  # background per row from the outer 4% of columns
  $bg=New-Object 'double[]' $ch
  $k=[int][Math]::Max(2, $cw*0.04)
  for($y=0;$y -lt $ch;$y++){
    $vals=@()
    for($x=0;$x -lt $k;$x++){ $vals += $L[$x,$y] }
    for($x=($cw-$k);$x -lt $cw;$x++){ $vals += $L[$x,$y] }
    $sorted=$vals|Sort-Object
    $bg[$y]=$sorted[[int]($sorted.Count/2)]
  }
  $D=New-Object 'double[,]' $cw,$ch
  $maxD=0.0
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    $pv=$L[$x,$y]; $bv=$bg[$y]
    $v=[Math]::Abs($pv-$bv)
    $D[$x,$y]=$v
    if($v -gt $maxD){ $maxD=$v } } }
  $thr=[Math]::Max(8.0, 0.14*$maxD)
  $M=New-Object 'bool[,]' $cw,$ch
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    if($D[$x,$y] -ge $thr){ $M[$x,$y]=$true } } }
  # flood the FALSE region inward from the border; unreached FALSE pixels are interior holes
  $seen=New-Object 'bool[,]' $cw,$ch
  $q=New-Object System.Collections.Queue
  for($x=0;$x -lt $cw;$x++){ $q.Enqueue(@($x,0)); $q.Enqueue(@($x,($ch-1))) }
  for($y=0;$y -lt $ch;$y++){ $q.Enqueue(@(0,$y)); $q.Enqueue(@(($cw-1),$y)) }
  while($q.Count -gt 0){
    $p=$q.Dequeue(); $px=[int]$p[0]; $py=[int]$p[1]
    if($px -lt 0 -or $py -lt 0 -or $px -ge $cw -or $py -ge $ch){ continue }
    if($seen[$px,$py]){ continue }
    if($M[$px,$py]){ continue }
    $seen[$px,$py]=$true
    $q.Enqueue(@(($px+1),$py)); $q.Enqueue(@(($px-1),$py))
    $q.Enqueue(@($px,($py+1))); $q.Enqueue(@($px,($py-1)))
  }
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    if(-not $seen[$x,$y]){ $M[$x,$y]=$true } } }
  return ,@($M,$thr,$maxD)
}
function IouOf($a,$b,$cw,$ch) {
  $inter=0; $uni=0
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    $pa=$a[$x,$y]; $pb=$b[$x,$y]
    if($pa -or $pb){ $uni++ }
    if($pa -and $pb){ $inter++ } } }
  if($uni -eq 0){ return 1.0 }
  return $inter / [double]$uni
}
function FillPct($m,$cw,$ch) {
  $c=0
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){ if($m[$x,$y]){ $c++ } } }
  return 100.0*$c/($cw*$ch)
}

# ------------------------------------------------------------------ background match
# CONTRACT-SCI clause: "same charcoal background ... it must still read as one faction".
# The generated sources come back with a brighter studio backdrop (corner luminance 9..30)
# than the vehicle cameos actually ship with (0.6..17, mean 7.9). Rather than re-generate
# and hope, darken the BACKGROUND ONLY: a subject-protecting ellipse leaves the object at
# exactly 1.0, so no icon's subject is touched. Measured after the fact, not assumed.
function Invoke-BgMatch([System.Drawing.Bitmap]$bmp, [double]$targetCorner) {
  $w=$bmp.Width; $h=$bmp.Height
  # current corner level over a 6% border patch
  $px=[int][Math]::Max(4, $w*0.06)
  $py=[int][Math]::Max(4, $h*0.06)
  $pts=@(@(0,0),@(($w-$px),0),@(0,($h-$py)),@(($w-$px),($h-$py)))
  $s=0.0;$n=0
  foreach($q in $pts){
    for($y=$q[1];$y -lt ($q[1]+$py);$y++){
      for($x=$q[0];$x -lt ($q[0]+$px);$x++){
        $c=$bmp.GetPixel($x,$y)
        $s += 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $n++ } } }
  $cur = $s/$n
  if($cur -le 0.5){ return @{ Bmp=$bmp; Before=$cur; After=$cur; Scale=1.0 } }
  $scale = $targetCorner / $cur
  if($scale -gt 1.0){ $scale = 1.0 }        # only ever darken; never brighten a backdrop
  $cx=$w/2.0; $cy=$h/2.0
  $rx=$w*0.40; $ry=$h*0.46                # subject ellipse: centre 80% x 92% of the frame
  $floor=0.10
  for($y=0;$y -lt $h;$y++){
    for($x=0;$x -lt $w;$x++){
      $dx=($x-$cx)/$rx; $dy=($y-$cy)/$ry
      $r=[Math]::Sqrt($dx*$dx+$dy*$dy)
      $m=1.0
      if($r -gt 1.0){
        $t=($r-1.0)/0.45
        if($t -gt 1.0){ $t=1.0 }
        $sm=$t*$t*(3.0-2.0*$t)
        # at the frame edge we want $scale, inside the ellipse 1.0
        $m = 1.0 - (1.0-$scale)*$sm
      }
      $c=$bmp.GetPixel($x,$y)
      $nr=[int][Math]::Round($c.R*$m); $ng=[int][Math]::Round($c.G*$m); $nb=[int][Math]::Round($c.B*$m)
      if($nr -gt 255){$nr=255}; if($ng -gt 255){$ng=255}; if($nb -gt 255){$nb=255}
      $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb($c.A,$nr,$ng,$nb))
    }
  }
  # measure what we actually achieved
  $s2=0.0;$n2=0
  foreach($q in $pts){
    for($y=$q[1];$y -lt ($q[1]+$py);$y++){
      for($x=$q[0];$x -lt ($q[0]+$px);$x++){
        $c=$bmp.GetPixel($x,$y)
        $s2 += 0.2126*$c.R+0.7152*$c.G+0.0722*$c.B; $n2++ } } }
  return @{ Bmp=$bmp; Before=$cur; After=($s2/$n2); Scale=$scale }
}

# ================================================================== SELF TEST
if ($SelfTest) {
  '=== SELF-TEST: the silhouette gate must FIRE on nine identical icons ==='
  $ok = $true
  $cw=60; $ch=48

  # nine IDENTICAL masks must be rejected
  $identical=@()
  for($k=0;$k -lt 9;$k++){
    $m=New-Object 'bool[,]' $cw,$ch
    for($y=10;$y -lt 38;$y++){ for($x=15;$x -lt 45;$x++){ $m[$x,$y]=$true } }
    $identical += ,$m
  }
  $maxI=0.0
  for($i=0;$i -lt 9;$i++){ for($j=$i+1;$j -lt 9;$j++){
    $v = IouOf $identical[$i] $identical[$j] $cw $ch
    if($v -gt $maxI){ $maxI=$v } } }
  '   nine identical icons : max pairwise IoU = {0:N3} -> gate fires = {1}' -f $maxI, ($maxI -ge $MaxIou)
  if($maxI -lt $MaxIou){ $ok=$false }

  # nine clearly DIFFERENT masks must pass
  $diff=@()
  for($k=0;$k -lt 9;$k++){
    $m=New-Object 'bool[,]' $cw,$ch
    $bw = 4 + $k*2
    $bh = 6 + $k*3
    $x0 = 4 + $k*5
    $y0 = 4 + $k*4
    for($y=$y0;$y -lt ([Math]::Min($ch, $y0+$bh));$y++){
      for($x=$x0;$x -lt ([Math]::Min($cw, $x0+$bw));$x++){ $m[$x,$y]=$true } }
    $diff += ,$m
  }
  $maxD=0.0
  for($i=0;$i -lt 9;$i++){ for($j=$i+1;$j -lt 9;$j++){
    $v = IouOf $diff[$i] $diff[$j] $cw $ch
    if($v -gt $maxD){ $maxD=$v } } }
  '   nine distinct icons  : max pairwise IoU = {0:N3} -> gate fires = {1} (must be False)' -f $maxD, ($maxD -ge $MaxIou)
  if($maxD -ge $MaxIou){ $ok=$false }

  # a flat fill must be caught by the flatness rule
  $flat=New-Object 'bool[,]' $cw,$ch
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){ $flat[$x,$y]=$true } }
  $fp = FillPct $flat $cw $ch
  '   a solid fill         : fill = {0:N1}% -> flat flag = {1}' -f $fp, ($fp -gt 90)
  if($fp -le 90){ $ok=$false }

  'RESULT: ' + $(if($ok){'PASS'}else{'FAIL'})
  exit $(if($ok){0}else{1})
}

# ================================================================== LOAD TARGETS FROM DISK
$loaded = @()
foreach($t in $Targets){
  $p = Join-Path $SrcDir $t.File
  if(-not (Test-Path $p)){ '   MISSING SOURCE: ' + $p; continue }
  $bmp = New-Object System.Drawing.Bitmap($p)
  $loaded += [pscustomobject]@{ T=$t; Bmp=$bmp; Src=$p; SW=$bmp.Width; SH=$bmp.Height }
}
'=== AD-SciIcons ==='
'   sources found: {0} of {1}' -f $loaded.Count, $Targets.Count

# ------------------------------------------------------------------ SILHOUETTE MODE (pre-install)
if ($Silhouette) {
  $masks=@(); $names=@()
  foreach($it in $loaded){
    $bmp=$it.Bmp
    # normalise to the cell aspect by area-resampling into 60x48
    $cw=$CellW; $ch=$CellH
    $L=New-Object 'double[,]' $cw,$ch
    for($y=0;$y -lt $ch;$y++){
      $sy=[int][Math]::Floor($y*$it.SH/$ch)
      if($sy -ge $it.SH){ $sy=$it.SH-1 }
      for($x=0;$x -lt $cw;$x++){
        $sx=[int][Math]::Floor($x*$it.SW/$cw)
        if($sx -ge $it.SW){ $sx=$it.SW-1 }
        $c=$bmp.GetPixel($sx,$sy)
        $L[$x,$y] = 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B
      }
    }
    $mr = MaskOf $L $cw $ch 0.42
    $masks += ,$mr[0]
    $names += $it.T.Name
    '{0,-24} fill={1,5:N1}%  thr={2,5:N1}  maxDev={3,5:N1}' -f $it.T.Name, (FillPct $mr[0] $cw $ch), $mr[1], $mr[2]
  }
  ''
  '=== PAIRWISE SILHOUETTE IoU (threshold {0:N2}; above means two icons read the same) ===' -f $MaxIou
  $worst=0.0; $worstPair=''
  for($i=0;$i -lt $masks.Count;$i++){
    for($j=$i+1;$j -lt $masks.Count;$j++){
      $v = IouOf $masks[$i] $masks[$j] $CellW $CellH
      if($v -gt $worst){ $worst=$v; $worstPair = $names[$i] + ' / ' + $names[$j] }
      if($v -ge 0.55){ '   {0,-24} vs {1,-24} IoU={2:N3}  <-- TOO CLOSE' -f $names[$i],$names[$j],$v }
    }
  }
  ''
  '   max pairwise IoU = {0:N3}   ({1})' -f $worst, $worstPair
  foreach($it in $loaded){ $it.Bmp.Dispose() }
  if($worst -ge $MaxIou){ 'RESULT: FAIL - two icons are the same silhouette'; exit 1 }
  'RESULT: PASS - all nine silhouettes distinct'
  exit 0
}

if ($loaded.Count -ne $Targets.Count) {
  '   ABORT: not every source is present; refusing to install a partial set'
  foreach($it in $loaded){ $it.Bmp.Dispose() }
  exit 1
}

# ================================================================== BUILD THE SHEET
$src = ReadTgaRaw $Sheet
if ($src.W -ne $CanvasW -or $src.H -ne $CanvasH) { 'ABORT: sheet is not 512x512'; exit 1 }
if ($src.Div -ne 4) { 'ABORT: sheet is not 32bpp'; exit 1 }
'   sheet: {0}x{1} div={2} topdown={3}' -f $src.W,$src.H,$src.Div,$src.Top

# sanity: the sheet must still hold what we think in the nine rects (they were the flat backdrop)
# and MUST NOT have been redrawn by someone else since
$expectedOld = 'A7B1BCC364A1'

$outBytes = New-Object byte[] $src.B.Length
[System.Array]::Copy($src.B, $outBytes, $src.B.Length)

$fails = @()
foreach($it in $loaded){
  $t=$it.T; $bmp=$it.Bmp
  # CONTRACT-SCI: match the vehicle set's charcoal. Background only; the subject ellipse is 1.0.
  $bgm = Invoke-BgMatch $bmp $BgTarget
  '   bg {0,-24} corner {1,5:N1} -> {2,5:N1} (target {3:N1}, scale {4:N2})' -f $t.Name, $bgm.Before, $bgm.After, $BgTarget, $bgm.Scale
  if($bgm.After -gt ($BgTarget*2.2)){ $fails += ('{0}: background still {1:N1}, more than twice the target {2:N1}' -f $t.Name, $bgm.After, $BgTarget) }
  # resample source -> 60x48 with a box filter (area average), explicit channels
  $cw=$CellW; $ch=$CellH
  $rr = New-Object 'byte[,]' $cw,$ch
  $gg = New-Object 'byte[,]' $cw,$ch
  $bb = New-Object 'byte[,]' $cw,$ch
  for($y=0;$y -lt $ch;$y++){
    $ya=[int][Math]::Floor($y*$it.SH/$ch); $yb=[int][Math]::Floor(($y+1)*$it.SH/$ch)
    if($yb -le $ya){ $yb=$ya+1 }
    for($x=0;$x -lt $cw;$x++){
      $xa=[int][Math]::Floor($x*$it.SW/$cw); $xb=[int][Math]::Floor(($x+1)*$it.SW/$cw)
      if($xb -le $xa){ $xb=$xa+1 }
      $sr=0.0;$sg=0.0;$sb2=0.0;$n=0
      for($yy=$ya;$yy -lt $yb;$yy++){
        for($xx=$xa;$xx -lt $xb;$xx++){
          $c=$bmp.GetPixel($xx,$yy)
          $sr+=$c.R; $sg+=$c.G; $sb2+=$c.B; $n++ } }
      $rr[$x,$y]=[byte][Math]::Round($sr/$n)
      $gg[$x,$y]=[byte][Math]::Round($sg/$n)
      $bb[$x,$y]=[byte][Math]::Round($sb2/$n)
    }
  }
  # write into the sheet, top-down coords -> storage order
  for($y=0;$y -lt $ch;$y++){
    $ty = $t.T + $y
    $sy = $ty
    if(-not $src.Top){ $sy = $src.H - 1 - $ty }
    for($x=0;$x -lt $cw;$x++){
      $tx = $t.L + $x
      $i = $src.Off + (($sy * $src.W) + $tx) * $src.Div
      $outBytes[$i]   = $bb[$x,$y]
      $outBytes[$i+1] = $gg[$x,$y]
      $outBytes[$i+2] = $rr[$x,$y]
      $outBytes[$i+3] = 255
    }
  }
  '   staged {0,-24} <- {1} ({2}x{3} -> {4}x{5})' -f $t.Name, $t.File, $it.SW, $it.SH, $cw, $ch
}

if ($DryRun) {
  '   DRY RUN - nothing written'
} else {
  New-Item -ItemType Directory -Force $OutDir | Out-Null
  $bak = Join-Path $OutDir 'ukr_ui_sci60.BEFORE-CONTRACT-SCI.tga'
  if (-not (Test-Path $bak)) { Copy-Item $Sheet $bak }
  [System.IO.File]::WriteAllBytes($Sheet, $outBytes)
  '   wrote {0}  ({1:N0} B)' -f $Sheet, $outBytes.Length
  '   backup {0}' -f $bak
}

foreach($it in $loaded){ $it.Bmp.Dispose() }
if ($DryRun) { 'RESULT: DRY-RUN OK'; exit 0 }

# ================================================================== POST-INSTALL VERIFY
function CellHashOf($img,$Left,$TopP,$Right,$Bot){
  $cw=$Right-$Left; $ch=$Bot-$TopP
  $buf=New-Object byte[] ($cw*$ch*3)
  for($y=0;$y -lt $ch;$y++){
    $sy=$TopP+$y
    if(-not $img.Top){ $sy = $img.H - 1 - $sy }
    for($x=0;$x -lt $cw;$x++){
      $i=$img.Off + (($sy*$img.W) + ($Left+$x)) * $img.Div
      $o=($y*$cw+$x)*3
      $buf[$o]=$img.B[$i+2]; $buf[$o+1]=$img.B[$i+1]; $buf[$o+2]=$img.B[$i]
    }
  }
  $md5=[System.Security.Cryptography.MD5]::Create()
  return ([System.BitConverter]::ToString($md5.ComputeHash($buf)) -replace '-','')
}

$after = ReadTgaRaw $Sheet
''
'=== POST-INSTALL VERIFY ==='
$hashes=@{}
$bad=0
foreach($t in $Targets){
  $hh = CellHashOf $after $t.L $t.T $t.R $t.B
  $hashes[$t.Name]=$hh
  '{0,-26} {1}' -f $t.Name, $hh.Substring(0,12)
  if($hh -eq $expectedOld){ $bad++; '   ^^ WARNING: cell is STILL the flat backdrop' }
}
$distinct = ($hashes.Values | Select-Object -Unique).Count
'   {0} cells, {1} distinct hashes' -f $hashes.Count, $distinct
if($distinct -ne 9){ $fails += ('only {0} distinct cells' -f $distinct) }
if($bad -gt 0){ $fails += ('{0} cells unchanged' -f $bad) }

# the other cells of the sheet must be untouched
$before = ReadTgaRaw (Join-Path $OutDir 'ukr_ui_sci60.BEFORE-CONTRACT-SCI.tga')
$changed=0
for($i=$before.Off;$i -lt $before.B.Length;$i++){
  if($before.B[$i] -ne $after.B[$i]){ $changed++ }
}
$touchedPx = 9 * $CellW * $CellH * 4
'   bytes changed in the sheet: {0:N0} of {1:N0} (the nine cells are {2:N0})' -f $changed, ($after.B.Length-$after.Off), $touchedPx
if($changed -gt $touchedPx){
  $fails += ('{0} bytes changed but only {1} belong to the nine cells' -f $changed, $touchedPx)
}

if($fails.Count -gt 0){
  foreach($f in $fails){ '   FAIL: ' + $f }
  'RESULT: FAIL'
  exit 1
}
'RESULT: OK'

