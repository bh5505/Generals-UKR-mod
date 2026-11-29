# A19-Chrome.ps1 - author the Ukrainian control-bar chrome (script-drawn flat plates).
#
# DESIGN-LAW: blue #0057B7 / yellow #FFD700, steel grays, tryzub only (no stars/domes/ribbons).
# Flat bevelled plates, not 3D renders - this is the one genre where script art is the right tool.
#
# Outputs:
#   mod\uk\Art\Textures\ukr_cb_base.tga    1024x256, art rows 55..255 cols 0..799 (base plate)
#   mod\uk\Art\Textures\ukr_cb_logo.tga    256x128,  art (1,1)-(140,110)      (RightHUD plaque)
#   mod\uk\Art\Textures\ukr_cb_levelup.tga 128x512,  art (1,1)-(98,431)        (rank-up arrow)
#   mod\uk\Art\Textures\ukr_cb_power.tga   512x512,  art (1,1)-(393,431)      (powers window)
#   mod\uk\Art\Textures\ukr_cb_small.tga   512x512,  34 parametric rects      (buttons + queue + frame + expbar)
#   mod\work\ui\UkraineChromeMappedImages.ini  (blocks to merge into HandCreated\UkraineMappedImages.INI)
#   mod\work\ui\CHROME-FRAGMENT.txt            (exact old->new lines for UkraineControlBarScheme.ini)
#
# PS 5.1 traps honoured: single-line param(), no bare + inside @(), case-unique variable names.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. (Join-Path $w 'tools\UiArt.ps1')
. (Join-Path $w 'tools\DdsOps.ps1')

$cbBlue    = UHex '#0057B7'
$cbBlueDk  = UHex '#003E80'
$cbYellow  = UHex '#FFD700'
$cbYellowDk= UHex '#B8960A'
$cbHi      = UHex '#39404C'   # bevel highlight
$cbPlateA  = UHex '#262B33'   # plate fill top
$cbPlateB  = UHex '#1D2127'   # plate fill mid
$cbPlateC  = UHex '#14171C'   # plate fill bottom
$cbInk     = UHex '#0C0E11'   # dark seam
$cbStencil = UHex '#F2F2E8'   # glyph off-white
$cbStencilDk = UHex '#5A6470' # glyph shadow / disabled glyph

# ---------------------------------------------------------------- plate primitives
function CBFill($img, [int]$x0, [int]$y0, [int]$wd, [int]$ht) {
  # vertical 3-stop steel gradient
  for ($yy = $y0; $yy -lt $y0 + $ht; $yy++) {
    $t = [Math]::Min(1.0, [Math]::Max(0.0, [double]($yy - $y0) / [Math]::Max(1, $ht - 1)))
    $col = if ($t -lt 0.35) { UMix $cbPlateA $cbPlateB ($t / 0.35) } else { UMix $cbPlateB $cbPlateC (($t - 0.35) / 0.65) }
    URect $img $x0 $yy $wd 1 $col
  }
}

function CBBevel($img, [int]$x0, [int]$y0, [int]$wd, [int]$ht, [int]$borderCol) {
  # 1px outer border + top bevel highlight + bottom shadow
  URect $img $x0 $y0 $wd 1 $borderCol
  URect $img $x0 ($y0 + $ht - 1) $wd 1 $cbInk
  URect $img $x0 $y0 1 $ht $borderCol
  URect $img ($x0 + $wd - 1) $y0 1 $ht $cbInk
  if ($ht -gt 2) { URect $img ($x0 + 1) ($y0 + 1) ($wd - 2) 1 $cbHi }
}

function CBYellowTick($img, [int]$x, [int]$y) {
  URect $img $x $y 3 2 $cbYellow
}

# ---------------------------------------------------------------- glyphs (stencil colour)
function CBGlyphGear($img, [double]$cx, [double]$cy, [double]$r, [int]$col) {
  URing $img $cx $cy ($r - 1.5) 2.5 $col
  for ($k = 0; $k -lt 6; $k++) {
    $ang = [Math]::PI / 3.0 * $k
    $tx = $cx + [Math]::Cos($ang) * ($r - 0.5)
    $ty = $cy + [Math]::Sin($ang) * ($r - 0.5)
    UDisc $img $tx $ty 1.6 $col
  }
  UDisc $img $cx $cy 1.4 $col
}

function CBGlyphMail($img, [double]$cx, [double]$cy, [double]$hw, [double]$hh, [int]$col) {
  $bx = [int]($cx - $hw); $by = [int]($cy - $hh)
  $bw = [int](2 * $hw); $bh = [int](2 * $hh)
  URect $img $bx $by $bw $bh $col
  URect $img ($bx + 1) ($by + 1) ($bw - 2) ($bh - 2) 0
  ULine $img $bx $by $cx $cy 1.2 $col
  ULine $img ($cx + $hw) $by $cx $cy 1.2 $col
}

function CBGlyphFlag($img, [double]$cx, [double]$cy, [double]$hh, [int]$col) {
  ULine $img $cx ($cy - $hh) $cx ($cy + $hh) 1.4 $col
  $xs = [double[]]@(($cx + 1), ($cx + 1 + 2.0 * $hh * 0.8), ($cx + 1))
  $ys = [double[]]@(($cy - $hh), ($cy - $hh * 0.45), ($cy - $hh * 0.05))
  UPoly $img $xs $ys $col
}

function CBGlyphHat($img, [double]$cx, [double]$cy, [double]$r, [int]$col) {
  # hard-hat: dome + brim
  for ($k = -6; $k -le 6; $k++) {
    $dx = $k / 6.0 * $r
    $dy = -1.0 * [Math]::Sqrt([Math]::Max(0.0, $r * $r - $dx * $dx)) * 0.75
    $hx = [int]($cx + $dx); $hy = [int]($cy + $dy)
    URect $img $hx $hy 1 2 $col
  }
  ULine $img ($cx - $r - 1.5) $cy ($cx + $r + 1.5) $cy 1.6 $col
}

function CBGlyphCross($img, [double]$cx, [double]$cy, [double]$r, [int]$col) {
  URing $img $cx $cy $r 1.6 $col
  ULine $img $cx ($cy - $r - 2.5) $cx ($cy - $r + 1.5) 1.4 $col
  ULine $img $cx ($cy + $r - 1.5) $cx ($cy + $r + 2.5) 1.4 $col
  ULine $img ($cx - $r - 2.5) $cy ($cx - $r + 1.5) $cy 1.4 $col
  ULine $img ($cx + $r - 1.5) $cy ($cx + $r + 2.5) $cy 1.4 $col
}

function CBGlyphChevron($img, [double]$cx, [double]$cy, [double]$hw, [int]$dir, [int]$col) {
  # dir = +1 chevron points up, -1 down; two strokes
  $sx = [double[]]@(($cx - $hw), $cx, ($cx + $hw))
  if ($dir -gt 0) {
    $syA = [double[]]@(($cy + 3.5), ($cy - 3.5), ($cy + 3.5))
    $syB = [double[]]@(($cy + 7.0), ($cy + 0.0), ($cy + 7.0))
  } else {
    $syA = [double[]]@(($cy - 3.5), ($cy + 3.5), ($cy - 3.5))
    $syB = [double[]]@(($cy - 7.0), ($cy + 0.0), ($cy - 7.0))
  }
  ULine $img $sx[0] $syA[0] $sx[1] $syA[1] 1.8 $col
  ULine $img $sx[1] $syA[1] $sx[2] $syA[2] 1.8 $col
  ULine $img $sx[0] $syB[0] $sx[1] $syB[1] 1.4 $col
  ULine $img $sx[1] $syB[1] $sx[2] $syB[2] 1.4 $col
}

# ---------------------------------------------------------------- small button factory
$script:CBGridNames = New-Object System.Collections.ArrayList
$script:CBGridRects = @{}

function CBButton($name, [int]$col, [int]$row, [int]$wd, [int]$ht, [string]$state, [scriptblock]$glyph) {
  # draws into the shared small atlas at grid cell (col,row)
  $img = $script:CBAtlas
  $x0 = 1 + $col * 68
  $y0 = 1 + $row * 32
  if ($x0 + $wd -gt 511 -or $y0 + $ht -gt 511) { throw ('cell ' + $name + ' overflows 512 atlas') }
  CBFill $img $x0 $y0 $wd $ht
  $border = $cbBlue
  if ($state -eq 'hi')   { $border = $cbYellow }
  if ($state -eq 'push') { $border = $cbBlueDk }
  if ($state -eq 'dis')  { $border = UHex '#23303F' }
  CBBevel $img $x0 $y0 $wd $ht $border
  if ($state -eq 'hi')   { CBYellowTick $img ($x0 + 2) ($y0 + 2) }
  if ($state -eq 'push') { CBYellowTick $img ($x0 + $wd - 5) ($y0 + $ht - 4) }
  $glyphCol = $cbStencil
  if ($state -eq 'dis') { $glyphCol = UDesat $cbStencil 0.6 }
  if ($state -eq 'push') { $glyphCol = UScale $cbStencil 0.85 }
  if ($null -ne $glyph) { & $glyph $img ($x0 + $wd / 2.0) ($y0 + $ht / 2.0) $glyphCol }
  $script:CBGridRects[$name] = @{ L = $x0; T = $y0; R = ($x0 + $wd); B = ($y0 + $ht) }
  [void]$script:CBGridNames.Add($name)
}

# ---------------------------------------------------------------- 1. base plate 1024x256
$baseImg = UImg 1024 256 0
# rows 0..54 stay transparent; the engine samples rows 55..255 only (Coords (0,55)-(799,255))
$plateTop = 55
$plateH = 200
# raised band (screen y399-416 = plate rows 0..17): dark under-band
for ($yy = 0; $yy -lt 18; $yy++) {
  $col = UMix (UHex '#171A20') (UHex '#101216') ([double]$yy / 17.0)
  URect $baseImg 0 ($plateTop + $yy) 800 1 $col
}
# main body rows 18..199
CBFill $baseImg 0 ($plateTop + 18) 800 ($plateH - 18)
# top edge of the main body: highlight + blue band + yellow hairline
URect $baseImg 0 ($plateTop + 18) 800 1 $cbHi
URect $baseImg 0 ($plateTop + 19) 800 6 $cbBlue
URect $baseImg 0 ($plateTop + 25) 800 2 $cbYellow
# left panel seam (behind the portrait + production queue): x 0..190 slightly lighter
for ($yy = ($plateTop + 27); $yy -lt ($plateTop + $plateH - 2); $yy++) {
  $t = [double]($yy - $plateTop - 27) / [Math]::Max(1, $plateH - 29)
  URect $baseImg 0 $yy 190 1 (UMix (UHex '#2A303A') (UHex '#191D23') $t)
}
URect $baseImg 190 ($plateTop + 27) 1 ($plateH - 29) $cbInk
URect $baseImg 191 ($plateTop + 27) 1 ($plateH - 29) $cbHi
# vertical seams every 66px in the command-button zone (x200..610)
foreach ($sx in @(266, 332, 398, 464, 530)) {
  URect $baseImg $sx ($plateTop + 27) 1 ($plateH - 29) $cbInk
  URect $baseImg ($sx + 1) ($plateTop + 27) 1 ($plateH - 29) (UHex '#2E343E')
}
# right zone (behind the RightHUD plaque): slightly darker panel
for ($yy = ($plateTop + 27); $yy -lt ($plateTop + $plateH - 2); $yy++) {
  $t = [double]($yy - $plateTop - 27) / [Math]::Max(1, $plateH - 29)
  URect $baseImg 620 $yy 179 1 (UMix (UHex '#1B1F26') (UHex '#12151A') $t)
}
URect $baseImg 619 ($plateTop + 27) 1 ($plateH - 29) $cbInk
# faint tryzub watermark in the right zone
UTrident $baseImg 710 ($plateTop + 120) 92 (UArgb 34 0 87 183) 'A'
# bottom shadow
URect $baseImg 0 ($plateTop + $plateH - 2) 800 2 $cbInk
WriteTga32 (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_base.tga') 1024 256 $baseImg.Px | Out-Null
Write-Host 'ukr_cb_base.tga written (1024x256)'

# ---------------------------------------------------------------- 2. RightHUD plaque 139x109
$logoImg = UImg 256 128 0
# translucent steel plate
for ($yy = 1; $yy -lt 110; $yy++) {
  $t = [double]($yy - 1) / 108.0
  $col = UMix (UHex '#262B33') (UHex '#15181D') $t
  $col = (UArgb 214 (UR $col) (UG $col) (UB $col))
  URect $logoImg 1 $yy 139 1 $col
}
# border: blue frame + yellow top hairline
URect $logoImg 1 1 139 1 $cbBlue
URect $logoImg 1 109 139 1 $cbBlueDk
URect $logoImg 1 1 1 109 $cbBlue
URect $logoImg 139 1 1 109 $cbBlueDk
URect $logoImg 2 2 137 1 $cbYellow
# corner rivets
foreach ($pt in @(@(5,5), @(134,5), @(5,104), @(134,104))) {
  UDisc $logoImg $pt[0] $pt[1] 1.6 (UArgb 150 255 215 0)
}
# tryzub watermark, centered, low alpha
UTrident $logoImg 70 58 64 (UArgb 52 0 87 183) 'A'
WriteTga32 (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_logo.tga') 256 128 $logoImg.Px | Out-Null
Write-Host 'ukr_cb_logo.tga written (256x128, art 139x109 at 1,1)'

# ---------------------------------------------------------------- 3. level-up arrow 97x430
$lvlImg = UImg 128 512 0
# tall upward arrow: shaft + head, blue with yellow outline
$ax0 = 20; $ax1 = 79; $mid = 49; $tip = 8; $base = 424
# shaft
UPoly $lvlImg ([double[]]@(($mid - 11), ($mid + 11), ($mid + 11), ($mid - 11))) ([double[]]@($base, $base, 150, 150)) $cbBlue
# head
UPoly $lvlImg ([double[]]@(($mid - 44), $mid, ($mid + 44), $mid)) ([double[]]@(($tip + 90), $tip, ($tip + 90), 150)) $cbBlue
# yellow outline: thin chevron above the head
ULine $lvlImg ($mid - 44) ($tip + 90) $mid $tip 3.0 $cbYellow
ULine $lvlImg $mid $tip ($mid + 44) ($tip + 90) 3.0 $cbYellow
ULine $lvlImg ($mid - 11) $base ($mid - 11) 150 2.5 $cbYellow
ULine $lvlImg ($mid + 11) $base ($mid + 11) 150 2.5 $cbYellow
ULine $lvlImg ($mid - 11) $base ($mid + 11) $base 2.5 $cbYellow
# inner white core line
ULine $lvlImg $mid ($tip + 14) $mid ($base - 6) 2.0 (UArgb 200 242 242 232)
WriteTga32 (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_levelup.tga') 128 512 $lvlImg.Px | Out-Null
Write-Host 'ukr_cb_levelup.tga written (128x512, art 97x430 at 1,1)'

# ---------------------------------------------------------------- 4. powers window 392x430
$pwrImg = UImg 512 512 0
CBFill $pwrImg 1 1 392 430
CBBevel $pwrImg 1 1 392 430 $cbBlue
# header band: blue with yellow rule
for ($yy = 3; $yy -lt 34; $yy++) {
  $t = [double]($yy - 3) / 30.0
  URect $pwrImg 3 $yy 386 1 (UMix (UHex '#0F63C9') (UHex '#00468F') $t)
}
URect $pwrImg 3 34 386 2 $cbYellow
# header tryzub mark
UTrident $pwrImg 30 20 26 $cbYellow 'C'
# 4x3 slot grid: 88x88 slots, 10px gutters, starting (14,52)
for ($r = 0; $r -lt 3; $r++) {
  for ($cc = 0; $cc -lt 4; $cc++) {
    $sx = 14 + $cc * 96
    $sy = 52 + $r * 96
    if ($sy + 88 -gt 420) { break }
    for ($yy = $sy; $yy -lt $sy + 88; $yy++) {
      $t = [Math]::Min(1.0, [Math]::Max(0.0, [double]($yy - $sy) / 87.0))
      URect $pwrImg $sx $yy 88 1 (UMix (UHex '#20242C') (UHex '#13161B') $t)
    }
    URect $pwrImg $sx $sy 88 1 $cbBlue
    URect $pwrImg $sx ($sy + 87) 88 1 $cbInk
    URect $pwrImg $sx $sy 1 88 $cbBlue
    URect $pwrImg ($sx + 87) $sy 1 88 $cbInk
    CBYellowTick $pwrImg ($sx + 2) ($sy + 2)
  }
}
# footer rule + plate
URect $pwrImg 3 424 386 2 $cbYellowDk
WriteTga32 (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_power.tga') 512 512 $pwrImg.Px | Out-Null
Write-Host 'ukr_cb_power.tga written (512x512, art 392x430 at 1,1)'

# ---------------------------------------------------------------- 5. small atlas 512x512
$script:CBAtlas = UImg 512 512 0
$colB = 0; $rowB = 0

# options trio + disabled (34x24) - gear glyph
CBButton 'Options_I' 0 0 34 24 'dis'  { param($im, $cx, $cy, $c) CBGlyphGear $im $cx $cy 7.5 $c }
CBButton 'Options'   1 0 34 24 'up'  { param($im, $cx, $cy, $c) CBGlyphGear $im $cx $cy 7.5 $c }
CBButton 'Options_H' 2 0 34 24 'hi'  { param($im, $cx, $cy, $c) CBGlyphGear $im $cx $cy 7.5 $c }
CBButton 'Options_P' 3 0 34 24 'push'{ param($im, $cx, $cy, $c) CBGlyphGear $im $cx $cy 7.5 $c }
# chat (34x24) - envelope
CBButton 'Chat_I' 4 0 34 24 'dis'  { param($im, $cx, $cy, $c) CBGlyphMail $im $cx $cy 10 7 $c }
CBButton 'Chat'   5 0 34 24 'up'   { param($im, $cx, $cy, $c) CBGlyphMail $im $cx $cy 10 7 $c }
CBButton 'Chat_H' 6 0 34 24 'hi'   { param($im, $cx, $cy, $c) CBGlyphMail $im $cx $cy 10 7 $c }
CBButton 'Chat_P' 0 1 34 24 'push' { param($im, $cx, $cy, $c) CBGlyphMail $im $cx $cy 10 7 $c }
# beacon (34x24) - flag
CBButton 'Beacon_I' 1 1 34 24 'dis'  { param($im, $cx, $cy, $c) CBGlyphFlag $im ($cx - 4) $cy 8 $c }
CBButton 'Beacon'   2 1 34 24 'up'   { param($im, $cx, $cy, $c) CBGlyphFlag $im ($cx - 4) $cy 8 $c }
CBButton 'Beacon_H' 3 1 34 24 'hi'   { param($im, $cx, $cy, $c) CBGlyphFlag $im ($cx - 4) $cy 8 $c }
CBButton 'Beacon_P' 4 1 34 24 'push' { param($im, $cx, $cy, $c) CBGlyphFlag $im ($cx - 4) $cy 8 $c }
# idle worker (34x25) - hard hat
CBButton 'Worker_E' 5 1 34 25 'up'   { param($im, $cx, $cy, $c) CBGlyphHat $im $cx $cy 8 $c }
CBButton 'Worker_H' 6 1 34 25 'hi'   { param($im, $cx, $cy, $c) CBGlyphHat $im $cx $cy 8 $c }
CBButton 'Worker_P' 0 2 34 25 'push' { param($im, $cx, $cy, $c) CBGlyphHat $im $cx $cy 8 $c }
CBButton 'Worker_I' 1 2 34 25 'dis'  { param($im, $cx, $cy, $c) CBGlyphHat $im $cx $cy 8 $c }
# general (65x29) - tryzub, grade C (tiny)
CBButton 'General'   2 2 65 29 'up'   { param($im, $cx, $cy, $c) UTrident $im $cx ($cy - 1) 22 $c 'C' }
CBButton 'General_H' 3 2 65 29 'hi'   { param($im, $cx, $cy, $c) UTrident $im $cx ($cy - 1) 22 $c 'C' }
CBButton 'General_P' 4 2 65 29 'push' { param($im, $cx, $cy, $c) UTrident $im $cx ($cy - 1) 22 $c 'C' }
CBButton 'General_I' 5 2 65 29 'dis'  { param($im, $cx, $cy, $c) UTrident $im $cx ($cy - 1) 22 $c 'C' }
# u-attack (22x24) - crosshair
CBButton 'UAttack_I' 6 2 22 24 'dis'  { param($im, $cx, $cy, $c) CBGlyphCross $im $cx $cy 6.5 $c }
CBButton 'UAttack_H' 0 3 22 24 'hi'   { param($im, $cx, $cy, $c) CBGlyphCross $im $cx $cy 6.5 $c }
CBButton 'UAttack_P' 1 3 22 24 'push' { param($im, $cx, $cy, $c) CBGlyphCross $im $cx $cy 6.5 $c }
# minmax trio (59x26) - both chevrons
CBButton 'MinMax'   2 3 59 26 'up'   { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 1 $c }
CBButton 'MinMax_H' 3 3 59 26 'hi'   { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 1 $c }
CBButton 'MinMax_P' 4 3 59 26 'push' { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 1 $c }
# toggle up trio (59x26) - single up chevron
CBButton 'TglUp_In'   5 3 59 26 'dis'  { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 1 $c }
CBButton 'TglUp_On'   6 3 59 26 'up'   { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 1 $c }
CBButton 'TglUp_Push' 0 4 59 26 'push' { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 1 $c }
# toggle down trio (59x26) - single down chevron
CBButton 'TglDn_In'   1 4 59 26 'dis'  { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 -1 $c }
CBButton 'TglDn_On'   2 4 59 26 'up'   { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 -1 $c }
CBButton 'TglDn_Push' 3 4 59 26 'push' { param($im, $cx, $cy, $c) CBGlyphChevron $im $cx $cy 9 -1 $c }

# production-queue slot 54x16
$qx = 1; $qy = 200
CBFill $script:CBAtlas $qx $qy 54 16
CBBevel $script:CBAtlas $qx $qy 54 16 $cbBlue
$script:CBGridRects['Queue'] = @{ L = $qx; T = $qy; R = ($qx + 54); B = ($qy + 16) }
[void]$script:CBGridNames.Add('Queue')

# empty command frame 55x47 (transparent centre, blue frame + yellow corner ticks)
$fx = 60; $fy = 200
URect $script:CBAtlas $fx $fy 55 1 $cbBlue
URect $script:CBAtlas $fx ($fy + 46) 55 1 $cbBlue
URect $script:CBAtlas $fx $fy 1 47 $cbBlue
URect $script:CBAtlas ($fx + 54) $fy 1 47 $cbBlue
foreach ($tk in @(@(1,1), @(51,1), @(1,44), @(51,44))) {
  URect $script:CBAtlas ($fx + $tk[0]) ($fy + $tk[1]) 3 2 $cbYellow
}
$script:CBGridRects['EmptyFrame'] = @{ L = $fx; T = $fy; R = ($fx + 55); B = ($fy + 47) }
[void]$script:CBGridNames.Add('EmptyFrame')

# exp bar 21x107: flag gradient, luminance preserving
$ex = 120; $ey = 200
for ($yy = 0; $yy -lt 107; $yy++) {
  $t = 1.0 - [double]$yy / 106.0   # bottom blue -> top yellow
  $lum = 0.45 + 0.35 * $t
  $br = 0; $bg = 87; $bb = 183
  $yr = 255; $yg = 215; $yb = 0
  $rr = [int](($br + ($yr - $br) * $t) * $lum)
  $gg = [int](($bg + ($yg - $bg) * $t) * $lum)
  $bbv = [int](($bb + ($yb - $bb) * $t) * $lum)
  if ($rr -gt 255) { $rr = 255 }; if ($gg -gt 255) { $gg = 255 }; if ($bbv -gt 255) { $bbv = 255 }
  URect $script:CBAtlas $ex ($ey + $yy) 21 1 (UArgb 255 $rr $gg $bbv)
}
URect $script:CBAtlas $ex $ey 21 1 $cbYellow
$script:CBGridRects['ExpBar'] = @{ L = $ex; T = $ey; R = ($ex + 21); B = ($ey + 107) }
[void]$script:CBGridNames.Add('ExpBar')

WriteTga32 (Join-Path $w 'mod\uk\Art\Textures\ukr_cb_small.tga') 512 512 $script:CBAtlas.Px | Out-Null
Write-Host ('ukr_cb_small.tga written (512x512, ' + $script:CBGridNames.Count + ' rects)')

# ---------------------------------------------------------------- 6. MappedImage blocks
function EmitImg($name, $tex, [int]$tw, [int]$th, [hashtable]$r) {
  $s = New-Object System.Collections.Generic.List[string]
  $s.Add('MappedImage ' + $name)
  $s.Add('  Texture = ' + $tex)
  $s.Add('  TextureWidth = ' + $tw)
  $s.Add('  TextureHeight = ' + $th)
  $s.Add('  Coords = Left:' + $r.L + ' Top:' + $r.T + ' Right:' + $r.R + ' Bottom:' + $r.B)
  $s.Add('  Status = NONE')
  $s.Add('End')
  $s.Add('')
  return ($s -join "`r`n")
}

$ini = New-Object System.Text.StringBuilder
[void]$ini.Append("; ===== CHROME-START (game-captured pass replacement chrome, authored by A19 script-drawing) =====`r`n`r`n")
[void]$ini.Append((EmitImg 'UkrCB_Base' 'ukr_cb_base.tga' 1024 256 @{ L = 0; T = 55; R = 799; B = 255 }))
[void]$ini.Append((EmitImg 'UkrCB_Logo' 'ukr_cb_logo.tga' 256 128 @{ L = 1; T = 1; R = 140; B = 110 }))
[void]$ini.Append((EmitImg 'UkrCB_LevelUP' 'ukr_cb_levelup.tga' 128 512 @{ L = 1; T = 1; R = 98; B = 431 }))
[void]$ini.Append((EmitImg 'UkrCB_PowerWindow' 'ukr_cb_power.tga' 512 512 @{ L = 1; T = 1; R = 393; B = 431 }))
$nameMap = @{
  'Options_I'   = 'UkrCB_Options_I'
  'Options'     = 'UkrCB_Options'
  'Options_H'   = 'UkrCB_Options_H'
  'Options_P'   = 'UkrCB_Options_P'
  'Chat_I'      = 'UkrCB_Chat_I'
  'Chat'        = 'UkrCB_Chat'
  'Chat_H'      = 'UkrCB_Chat_H'
  'Chat_P'      = 'UkrCB_Chat_P'
  'Beacon_I'    = 'UkrCB_Beacon_I'
  'Beacon'      = 'UkrCB_Beacon'
  'Beacon_H'    = 'UkrCB_Beacon_H'
  'Beacon_P'    = 'UkrCB_Beacon_P'
  'Worker_E'    = 'UkrCB_Worker_E'
  'Worker_H'    = 'UkrCB_Worker_H'
  'Worker_P'    = 'UkrCB_Worker_P'
  'Worker_I'    = 'UkrCB_Worker_I'
  'General'     = 'UkrCB_General'
  'General_H'   = 'UkrCB_General_H'
  'General_P'   = 'UkrCB_General_P'
  'General_I'   = 'UkrCB_General_I'
  'UAttack_I'   = 'UkrCB_UAttack_I'
  'UAttack_H'   = 'UkrCB_UAttack_H'
  'UAttack_P'   = 'UkrCB_UAttack_P'
  'MinMax'      = 'UkrCB_MinMax'
  'MinMax_H'    = 'UkrCB_MinMax_H'
  'MinMax_P'    = 'UkrCB_MinMax_P'
  'TglUp_In'    = 'UkrCB_TglUp_In'
  'TglUp_On'    = 'UkrCB_TglUp_On'
  'TglUp_Push'  = 'UkrCB_TglUp_Push'
  'TglDn_In'    = 'UkrCB_TglDn_In'
  'TglDn_On'    = 'UkrCB_TglDn_On'
  'TglDn_Push'  = 'UkrCB_TglDn_Push'
  'Queue'       = 'UkrCB_Queue'
  'EmptyFrame'  = 'UkrCB_EmptyFrame'
  'ExpBar'      = 'UkrCB_ExpBar'
}
foreach ($nm in $script:CBGridNames) {
  $r = $script:CBGridRects[$nm]
  [void]$ini.Append((EmitImg $nameMap[$nm] 'ukr_cb_small.tga' 512 512 $r))
}
[void]$ini.Append("; ===== CHROME-END =====`r`n")
[System.IO.File]::AppendAllText((Join-Path $w 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'), $ini.ToString(), [System.Text.Encoding]::ASCII)
Write-Host 'MappedImage blocks appended to HandCreated\UkraineMappedImages.INI'

# ---------------------------------------------------------------- 7. scheme fragment
$frag = New-Object System.Collections.Generic.List[string]
$fragLines = $null
$frag = New-Object System.Collections.Generic.List[string]
[void]$frag.Add('# CHROME PASS - exact old -> new lines for mod\uk\Data\INI\ControlBarScheme\UkraineControlBarScheme.ini')
[void]$frag.Add('# Each OLD line appears in ALL FOUR scheme blocks (base + 3 generals). Apply at EVERY occurrence.')
[void]$frag.Add('# Nothing else in the scheme changes. Generated by tools\A19-Chrome.ps1.')
[void]$frag.Add('')
$pairs = @(
  @{ o = 'QueueButtonImage SCBigButton';              n = 'QueueButtonImage UkrCB_Queue' },
  @{ o = 'RightHUDImage SULogo';                      n = 'RightHUDImage UkrCB_Logo' },
  @{ o = 'GenArrow GLALevelUP';                       n = 'GenArrow UkrCB_LevelUP' },
  @{ o = 'PowerPurchaseImage GeneralsPowerWindow_GLA'; n = 'PowerPurchaseImage UkrCB_PowerWindow' },
  @{ o = 'ExpBarForegroundImage SUExpBar';            n = 'ExpBarForegroundImage UkrCB_ExpBar' },
  @{ o = 'ImageName InGameUIGLABase';                 n = 'ImageName UkrCB_Base' },
  @{ o = 'CommandMarkerImage SUEmptyFrame';           n = 'CommandMarkerImage UkrCB_EmptyFrame' },
  @{ o = 'GenBarButtonIn SUBarButtonGen2IN';          n = $null },
  @{ o = 'GenBarButtonOn SUBarButtonGen2ON';          n = $null },
  @{ o = 'ToggleButtonUpIn SUMaxMinHU';               n = 'ToggleButtonUpIn UkrCB_TglUp_In' },
  @{ o = 'ToggleButtonUpOn SUMaxMinU';                n = 'ToggleButtonUpOn UkrCB_TglUp_On' },
  @{ o = 'ToggleButtonUpPushed SUMaxMinPU';           n = 'ToggleButtonUpPushed UkrCB_TglUp_Push' },
  @{ o = 'ToggleButtonDownIn SUMaxMinH';              n = 'ToggleButtonDownIn UkrCB_TglDn_In' },
  @{ o = 'ToggleButtonDownOn SUMaxMin';               n = 'ToggleButtonDownOn UkrCB_TglDn_On' },
  @{ o = 'ToggleButtonDownPushed SUMaxMinP';          n = 'ToggleButtonDownPushed UkrCB_TglDn_Push' },
  @{ o = 'OptionsButtonDisabled SUOptionsI';          n = 'OptionsButtonDisabled UkrCB_Options_I' },
  @{ o = 'BuddyButtonDisabled SUChatI';               n = 'BuddyButtonDisabled UkrCB_Chat_I' },
  @{ o = 'BeaconButtonDisabled SUBeaconI';            n = 'BeaconButtonDisabled UkrCB_Beacon_I' },
  @{ o = 'OptionsButtonEnable SUOptions';             n = 'OptionsButtonEnable UkrCB_Options' },
  @{ o = 'OptionsButtonHightlited SUOptionsH';        n = 'OptionsButtonHightlited UkrCB_Options_H' },
  @{ o = 'OptionsButtonPushed SUOptionsP';            n = 'OptionsButtonPushed UkrCB_Options_P' },
  @{ o = 'IdleWorkerButtonEnable SUWorkerE';          n = 'IdleWorkerButtonEnable UkrCB_Worker_E' },
  @{ o = 'IdleWorkerButtonHightlited SUWorkerH';      n = 'IdleWorkerButtonHightlited UkrCB_Worker_H' },
  @{ o = 'IdleWorkerButtonPushed SUWorkerP';          n = 'IdleWorkerButtonPushed UkrCB_Worker_P' },
  @{ o = 'IdleWorkerButtonDisabled SUWorkerI';        n = 'IdleWorkerButtonDisabled UkrCB_Worker_I' },
  @{ o = 'BuddyButtonEnable SUChat';                  n = 'BuddyButtonEnable UkrCB_Chat' },
  @{ o = 'BuddyButtonHightlited SUChatH';             n = 'BuddyButtonHightlited UkrCB_Chat_H' },
  @{ o = 'BuddyButtonPushed SUChatP';                 n = 'BuddyButtonPushed UkrCB_Chat_P' },
  @{ o = 'BeaconButtonEnable SUBeacon';               n = 'BeaconButtonEnable UkrCB_Beacon' },
  @{ o = 'BeaconButtonHightlited SUBeaconH';          n = 'BeaconButtonHightlited UkrCB_Beacon_H' },
  @{ o = 'BeaconButtonPushed SUBeaconP';              n = 'BeaconButtonPushed UkrCB_Beacon_P' },
  @{ o = 'GeneralButtonEnable SUGeneral';             n = 'GeneralButtonEnable UkrCB_General' },
  @{ o = 'GeneralButtonHightlited SUGeneralH';        n = 'GeneralButtonHightlited UkrCB_General_H' },
  @{ o = 'GeneralButtonPushed SUGeneralP';            n = 'GeneralButtonPushed UkrCB_General_P' },
  @{ o = 'GeneralButtonDisabled SUGeneralI';          n = 'GeneralButtonDisabled UkrCB_General_I' },
  @{ o = 'UAttackButtonEnable SUUAttackI';            n = 'UAttackButtonEnable UkrCB_UAttack_I' },
  @{ o = 'UAttackButtonHightlited SUUAttackH';        n = 'UAttackButtonHightlited UkrCB_UAttack_H' },
  @{ o = 'UAttackButtonPushed SUUAttackP';            n = 'UAttackButtonPushed UkrCB_UAttack_P' },
  @{ o = 'MinMaxButtonEnable SUMinMax';               n = 'MinMaxButtonEnable UkrCB_MinMax' },
  @{ o = 'MinMaxButtonHightlited SUMinMaxH';          n = 'MinMaxButtonHightlited UkrCB_MinMax_H' },
  @{ o = 'MinMaxButtonPushed SUMinMaxP';              n = 'MinMaxButtonPushed UkrCB_MinMax_P' }
)
foreach ($p in $pairs) {
  if ($null -eq $p.n) {
    [void]$frag.Add('# SKIP (no replacement authored - see CHROME-PASS.md): ' + $p.o)
    continue
  }
  [void]$frag.Add(('OLD: {0}' -f $p.o))
  [void]$frag.Add(('NEW: {0}' -f $p.n))
  [void]$frag.Add('')
}
[System.IO.File]::WriteAllLines((Join-Path $w 'mod\work\ui\CHROME-FRAGMENT.txt'), $frag, [System.Text.Encoding]::ASCII)
Write-Host 'scheme fragment written -> mod\work\ui\CHROME-FRAGMENT.txt'
