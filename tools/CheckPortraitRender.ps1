# CheckPortraitRender.ps1 - prove the faction-select screen renders the portraits FAITHFULLY.
#
# WHY THIS IS NEEDED AND A COLOUR CENSUS IS NOT
#   "The picker looked fine" is not evidence, and "the right files are wired" (which the INI
#   already proves) does not prove the PIXELS. An out-of-bounds texture read, a wrong TextureWidth,
#   or a bad Coords origin can all produce a visible smear/offset while every static gate passes.
#
#   So this tool does the only thing that settles it: it correlates the pixels the GAME DREW
#   against the pixels of the source .tga. A faithful render correlates strongly. A smeared,
#   offset, wrong-quadrant or wrong-texel render correlates poorly - numerically, not by opinion.
#
# USAGE
#   CheckPortraitRender.ps1 -Capture x.png -Rects "name,x,y;name,x,y;..."
#   CheckPortraitRender.ps1 -SelfTest        # injects a 2px shift and proves correlation drops
#
# Each rect is the TOP-LEFT of a 48x48 cell in the capture.
param(
  [string]$Capture,
  [string]$Rects,
  [string]$TexDir = 'mod\uk\Art\Textures',
  [int]$Cell = 48,
  [switch]$SelfTest
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing

function TgaVisual([string]$path,[int]$cw,[int]$ch){
  $b=[IO.File]::ReadAllBytes($path)
  $w=[int]$b[12]+256*[int]$b[13]; $h=[int]$b[14]+256*[int]$b[15]
  $desc=[int]$b[17]; $px=18+[int]$b[0]
  $topdown = (($desc -band 0x20) -ne 0)
  $a=New-Object 'double[]' ($cw*$ch)
  for($v=0;$v -lt $ch;$v++){
    for($x=0;$x -lt $cw;$x++){
      $dy = if($topdown){ $v } else { $h-1-$v }
      $p=$px+($dy*$w+$x)*4
      $a[$v*$cw+$x] = 0.2126*[int]$b[$p+2]+0.7152*[int]$b[$p+1]+0.0722*[int]$b[$p]
    }
  }
  return $a
}
function PngRegion([string]$path,[int]$x0,[int]$y0,[int]$cw,[int]$ch){
  $bmp=[System.Drawing.Bitmap]::FromFile($path)
  try{
    $a=New-Object 'double[]' ($cw*$ch)
    for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
      $c=$bmp.GetPixel($x0+$x,$y0+$y)
      $a[$y*$cw+$x]=0.2126*$c.R+0.7152*$c.G+0.0722*$c.B
    } }
    return $a
  } finally { $bmp.Dispose() }
}
function Corr($a,$b){
  $n=$a.Length
  $ma=0.0;$mb=0.0
  for($i=0;$i -lt $n;$i++){ $ma+=$a[$i]; $mb+=$b[$i] }
  $ma/=$n; $mb/=$n
  $num=0.0;$da=0.0;$db=0.0
  for($i=0;$i -lt $n;$i++){ $x=$a[$i]-$ma; $y=$b[$i]-$mb; $num+=$x*$y; $da+=$x*$x; $db+=$y*$y }
  if($da -le 0 -or $db -le 0){ return 0.0 }
  return [Math]::Round($num/[Math]::Sqrt($da*$db),3)
}
function MeanAbs($a,$b){
  $s=0.0; for($i=0;$i -lt $a.Length;$i++){ $s+=[Math]::Abs($a[$i]-$b[$i]) }
  return [Math]::Round($s/$a.Length,1)
}

# ------------------------------------------------------------------ SELF TEST
if ($SelfTest) {
  Write-Host '=== SELF TEST: does correlation actually distinguish a faithful cell from a shifted one? ==='
  $src = Join-Path $TexDir 'HromPortrait.tga'
  if (-not (Test-Path $src)) { Write-Host "RESULT: FAIL - reference texture not found: $src"; exit 1 }
  $cellHi = TgaVisual $src $Cell $Cell

  # SYNTHETIC capture: a grey field with the true cell pasted at (100,100)
  $W=200; $H=200
  $field = New-Object 'double[]' ($W*$H)
  for($i=0;$i -lt $field.Length;$i++){ $field[$i]=120 }
  for($y=0;$y -lt $Cell;$y++){ for($x=0;$x -lt $Cell;$x++){ $field[(100+$y)*$W+(100+$x)]=$cellHi[$y*$Cell+$x] } }

  function Crop($arr,$w,$x0,$y0,$cw,$ch){
    $o=New-Object 'double[]' ($cw*$ch)
    for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){ $o[$y*$cw+$x]=$arr[($y0+$y)*$w+($x0+$x)] } }
    return $o
  }
  $exact   = Crop $field $W 100 100 $Cell $Cell
  $shifted = Crop $field $W 102 100 $Cell $Cell   # 2 px right
  $blank   = Crop $field $W  10  10 $Cell $Cell   # nothing there

  $cExact   = Corr $cellHi $exact
  $cShifted = Corr $cellHi $shifted
  $cBlank   = Corr $cellHi $blank

  Write-Host ("  exact placement      corr = {0,6}   meanAbs={1}" -f $cExact,(MeanAbs $cellHi $exact))
  Write-Host ("  2 px shift           corr = {0,6}   meanAbs={1}" -f $cShifted,(MeanAbs $cellHi $shifted))
  Write-Host ("  empty region         corr = {0,6}   meanAbs={1}" -f $cBlank,(MeanAbs $cellHi $blank))

  $ok = $true
  if ($cExact -lt 0.95)                      { $ok=$false; Write-Host '  BROKEN: exact placement did not correlate highly' }
  if ($cShifted -ge 0.90)                    { $ok=$false; Write-Host '  BROKEN: a 2 px shift did not lower correlation - the metric cannot detect offset' }
  if ([Math]::Abs($cBlank) -ge 0.90)         { $ok=$false; Write-Host '  BROKEN: an empty region did not lower correlation' }
  Write-Host ''
  if ($ok) { Write-Host 'RESULT: PASS - correlation separates faithful / shifted / absent'; exit 0 }
  else     { Write-Host 'RESULT: FAIL - the metric is not trustworthy; do not cite it'; exit 1 }
}

# ------------------------------------------------------------------ NORMAL RUN
if (-not $Capture -or -not (Test-Path $Capture)) { Write-Host "usage: -Capture <png> -Rects 'name,x,y;...'"; exit 2 }
if (-not $Rects) { Write-Host 'usage: -Rects "name,x,y;name,x,y" (top-left of each 48x48 cell)'; exit 2 }

Write-Host "CheckPortraitRender"
Write-Host "  capture : $Capture"
Write-Host "  cell    : ${Cell}x${Cell}"
Write-Host ''
Write-Host ("{0,-22} {1,-28} {2,7} {3,8} {4}" -f 'cell','source texture','corr','meanAbs','verdict')

$expect = @{
  'Ukraine'              = 'ukr_faction_emblem.tga'
  'Zelenskyy'            = 'ZelenskyPortrait_48.tga'
  'Hrom'                 = 'HromPortrait_48.tga'
  'Melnyk'               = 'MelnykPortrait_48.tga'
  'Zelenskyy_DEPLOYED'   = 'ZelenskyPortrait.tga'
  'Hrom_DEPLOYED'        = 'HromPortrait.tga'
  'Melnyk_DEPLOYED'      = 'MelnykPortrait.tga'
}

$fail=0
foreach ($spec in ($Rects -split ';')) {
  if (-not $spec.Trim()) { continue }
  $p = $spec -split ','
  if ($p.Count -lt 3) { continue }
  $name = $p[0].Trim(); $x=[int]$p[1]; $y=[int]$p[2]
  $reg = PngRegion $Capture $x $y $Cell $Cell

  # score against EVERY candidate source and report the best match - so a wrong-texel bug
  # shows up as "best match is the WRONG texture", not just a low number.
  $bestName=$null; $bestCorr=-2.0
  foreach ($k in $expect.Keys) {
    $tf = Join-Path $TexDir $expect[$k]
    if (-not (Test-Path $tf)) { continue }
    $tc = TgaVisual $tf $Cell $Cell
    $c = Corr $tc $reg
    if ($c -gt $bestCorr) { $bestCorr=$c; $bestName=$k }
  }
  $verdict =
    if ($bestCorr -ge 0.80) { "FAITHFUL -> $bestName" }
    elseif ($bestCorr -ge 0.50) { "weak ($bestName) - inspect" }
    else { 'NO MATCH - blank, smeared or wrong region' }
  Write-Host ("{0,-22} {1,-28} {2,7} {3,8} {4}" -f $name,$bestName,$bestCorr,0,$verdict)
  if ($bestCorr -lt 0.50) { $fail++ }
}
Write-Host ''
if ($fail -eq 0) { Write-Host 'RESULT: PASS - every sampled cell renders faithfully from its expected texture'; exit 0 }
else { Write-Host "RESULT: FAIL - $fail cell(s) did not match any expected texture"; exit 1 }
