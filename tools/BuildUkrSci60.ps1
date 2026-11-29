# BuildUkrSci60.ps1 - build the drawn 60x48 science / upgrade / unit cameos.
#
# SINGLE MAPPEDIMAGE SOURCE (important):
#   This tool does NOT write its own MappedImage INI. It APPENDS its 30 blocks to the one
#   faction UI INI, mod\uk\Data\INI\MappedImages\UkraineMappedImages.INI, so there is exactly
#   one definition per image name in the whole overlay. Three files had each defined the same
#   29 names, which meant the icon a player saw depended on directory load order.
#
#   Consequence: this tool is now the ONLY writer of the science section of that INI. The
#   section is delimited by SCI-BEGIN / SCI-END marker comments and is replaced wholesale on
#   every build, so re-running is idempotent and no stale copy is left behind.
#
# NAMESPACE
#   mod\uk\Art\Textures\ukr_ui_sci60.tga       512x512, 60x48 cells, 62/50 pitch
#   ...UkraineMappedImages.INI science section
#   mod\work\ui\preview\ukr_sci60_*.png
#
#   A concurrent writer produced a separate 32x32 flat-badge set (ukr_ui_science_icons.tga).
#   That set, its generator and its INI are preserved read-only in mod\work\ui\superseded\
#   and are NOT shipped: they are a different design language (gold glyph on flag-blue field,
#   wrong size for the 60x48 cameo slot) and would re-introduce duplicate image names.
#
# OUTPUTS
#   mod\uk\Art\Textures\ukr_ui_sci60.tga
#   mod\uk\Data\INI\MappedImages\UkraineMappedImages.INI   (science section replaced)
#   mod\work\ui\preview\ukr_sci60_sheet_4x.png
#   mod\work\ui\preview\ukr_sci60_strip_1x.png
#   stdout: measured grade and edge statistics
#
# GRADE TARGET (measured, tools\UiIconClassStats.ps1): the base game's own icon-type cameos
# average L=130.4, S=0.307, SD=64.1. The 47-cameo mean (L=135, S=0.300, SD=68.6) is
# contaminated by sky and sand inside photographs and is NOT the right target for a drawn icon.
#
# Usage
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\BuildUkrSci60.ps1
#   powershell ... -File tools\BuildUkrSci60.ps1 -Only ukr_sci_recon,ukr_sci_fpv
param(
  [string]$OutDir    = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$FactionIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages\UkraineMappedImages.INI',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview',
  [string]$SheetName = 'ukr_ui_sci60.tga',
  [int]$SheetSize    = 512,
  [int]$CellsPerRow  = 8,
  [double]$TargetL   = 130.0,
  [double]$TargetS   = 0.307,
  [double]$TargetSD  = 64.0,
  [string]$Only      = '',
  [switch]$NoIni
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiCameo.ps1')     # CGrain
. (Join-Path $PSScriptRoot 'UkrSubjects60.ps1')

$script:CanvasW = 120      # 2x supersample of the 60x48 cameo
$script:CanvasH = 96
$script:CameoW  = 60
$script:CameoH  = 48

# ------------------------------------------------------------------ registry
# Order is packing order; do not reorder once the INI has shipped (rects move).
$script:IconOrder = @(
  'ukr_sci_recon', 'ukr_sci_repair', 'ukr_sci_fpv', 'ukr_sci_territorial',
  'ukr_sci_salvage', 'ukr_sci_motorpool', 'ukr_sci_relay', 'ukr_sci_fibre',
  'ukr_sci_artillery', 'ukr_sci_spg', 'ukr_sci_ammo', 'ukr_sci_armour',
  'ukr_sci_ew', 'ukr_sci_counterbattery', 'ukr_sci_repair1', 'ukr_sci_repair2',
  'ukr_sci_repair3', 'ukr_sci_himars', 'ukr_sci_air', 'ukr_sci_deep2',
  'ukr_sci_mobilise', 'ukr_upg_salvage', 'ukr_upg_ap', 'ukr_upg_armour',
  'ukr_upg_cbt', 'ukr_upg_fibre', 'ukr_upg_mig', 'ukr_act_repair',
  'ukr_unit_recon', 'ukr_unit_fpv'
)

$script:Subject = @{
  'ukr_sci_recon'          = 'quadcopter over a treeline, kneeling operator with controller'
  'ukr_sci_repair'         = 'mechanic under a raised bonnet, welding arc as the light'
  'ukr_sci_fpv'            = 'FPV quad with a shaped-charge cone, goggles lower right'
  'ukr_sci_territorial'    = 'volunteer in civvies, hi-vis vest, rifle, taped magazine'
  'ukr_sci_salvage'        = 'crane hook over a stripped hull, track links on the ground'
  'ukr_sci_motorpool'      = 'hull on jack stands, mismatched wheels, one track off'
  'ukr_sci_relay'          = 'three drones in a daisy chain, signal arcs between'
  'ukr_sci_fibre'          = 'cable spool with a drone at the loose end'
  'ukr_sci_artillery'      = 'towed howitzer, long barrel, split trail'
  'ukr_sci_spg'            = 'tracked self-propelled gun, turret and long barrel'
  'ukr_sci_ammo'           = 'two APFSDS rounds, one sectioned to the penetrator'
  'ukr_sci_armour'         = 'hull plate with ERA bricks, one brick missing'
  'ukr_sci_ew'             = 'antenna mast and a spectrum trace with one band blacked out'
  'ukr_sci_counterbattery' = 'radar dish, incoming and counter arcs, impact reticle'
  'ukr_sci_repair1'        = 'patched and welded hull plate with mismatched sections'
  'ukr_sci_repair2'        = 'recovery winch, snatch block and tow hook'
  'ukr_sci_repair3'        = 'jerrycan feeding a vehicle, fuel drops'
  'ukr_sci_himars'         = 'elevated rocket pod, launch smoke, wheeled chassis'
  'ukr_sci_air'            = 'MiG nose with patch panels and a swept wing'
  'ukr_sci_deep2'          = 'winged strike missile and a target reticle'
  'ukr_sci_mobilise'       = 'lit recruiting-office doorway with a queue'
  'ukr_upg_salvage'        = 'chain and heavy hook'
  'ukr_upg_ap'             = 'single sectioned APFSDS round'
  'ukr_upg_armour'         = 'plate with four ERA bricks, one missing'
  'ukr_upg_cbt'            = 'falling round crossing a sensor arc and a radar blip'
  'ukr_upg_fibre'          = 'spool and cable to a drone'
  'ukr_upg_mig'            = 'delta-wing jet from above'
  'ukr_act_repair'         = 'oversized wrench with a spark at the jaw'
  'ukr_unit_recon'         = 'recon drone, large sensor lens and scan cone'
  'ukr_unit_fpv'           = 'FPV drone in flight, charge cone, motion streaks'
}

function DrawIcon { param($img, [string]$name)
  switch ($name) {
    'ukr_sci_recon'          { DrawSciRecon $img }
    'ukr_sci_repair'         { DrawSciRepair $img }
    'ukr_sci_fpv'            { DrawSciFpv $img }
    'ukr_sci_territorial'    { DrawSciTerritorial $img }
    'ukr_sci_salvage'        { DrawSciSalvage $img }
    'ukr_sci_motorpool'      { DrawSciMotorpool $img }
    'ukr_sci_relay'          { DrawSciRelay $img }
    'ukr_sci_fibre'          { DrawSciFibre $img }
    'ukr_sci_artillery'      { DrawSciArtillery $img }
    'ukr_sci_spg'            { DrawSciSpg $img }
    'ukr_sci_ammo'           { DrawSciAmmo $img }
    'ukr_sci_armour'         { DrawSciArmour $img }
    'ukr_sci_ew'             { DrawSciEw $img }
    'ukr_sci_counterbattery' { DrawSciCounterbattery $img }
    'ukr_sci_repair1'        { DrawSciRepair1 $img }
    'ukr_sci_repair2'        { DrawSciRepair2 $img }
    'ukr_sci_repair3'        { DrawSciRepair3 $img }
    'ukr_sci_himars'         { DrawSciHimars $img }
    'ukr_sci_air'            { DrawSciAir $img }
    'ukr_sci_deep2'          { DrawSciDeep2 $img }
    'ukr_sci_mobilise'       { DrawSciMobilise $img }
    'ukr_upg_salvage'        { DrawUpgSalvage $img }
    'ukr_upg_ap'             { DrawUpgAp $img }
    'ukr_upg_armour'         { DrawUpgArmour $img }
    'ukr_upg_cbt'            { DrawUpgCbt $img }
    'ukr_upg_fibre'          { DrawUpgFibre $img }
    'ukr_upg_mig'            { DrawUpgMig $img }
    'ukr_act_repair'         { DrawActRepair $img }
    'ukr_unit_recon'         { DrawUnitRecon $img }
    'ukr_unit_fpv'           { DrawUnitFpv $img }
    default { throw "no drawing for $name" }
  }
}

# ------------------------------------------------------------------ raster utilities
function SDown2 { param($src)
  $ow = [int]($src.W / 2); $oh = [int]($src.H / 2)
  $dst = UImg $ow $oh 0
  for ($yy = 0; $yy -lt $oh; $yy++) {
    for ($xx = 0; $xx -lt $ow; $xx++) {
      $accA = 0; $accR = 0; $accG = 0; $accB = 0
      for ($sy = 0; $sy -lt 2; $sy++) {
        $row = ($yy * 2 + $sy) * $src.W
        for ($sx = 0; $sx -lt 2; $sx++) {
          $c = $src.Px[$row + $xx * 2 + $sx]
          $al = UA $c
          $accA += $al; $accR += (UR $c) * $al; $accG += (UG $c) * $al; $accB += (UB $c) * $al
        }
      }
      if ($accA -le 0) { $dst.Px[$yy * $ow + $xx] = 0; continue }
      $dst.Px[$yy * $ow + $xx] = (UArgb ([int]($accA / 4)) ([int]($accR / $accA)) ([int]($accG / $accA)) ([int]($accB / $accA)))
    }
  }
  return $dst
}

function SStats { param($img)
  $n = 0; $sl = 0.0; $ss = 0.0
  $vals = New-Object System.Collections.Generic.List[double]
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    if ((UA $c) -lt 8) { continue }
    $rr = [double](UR $c); $gg = [double](UG $c); $bb = [double](UB $c)
    $lum = 0.299 * $rr + 0.587 * $gg + 0.114 * $bb
    $mx = [Math]::Max($rr, [Math]::Max($gg, $bb)); $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
    $sat = 0.0
    if ($mx -gt 0) { $sat = ($mx - $mn) / $mx }
    $sl += $lum; $ss += $sat; $vals.Add($lum); $n++
  }
  if ($n -eq 0) { return @{ L = 0; S = 0; SD = 0; N = 0 } }
  $mean = $sl / $n
  $var = 0.0
  foreach ($v in $vals) { $var += ($v - $mean) * ($v - $mean) }
  return @{ L = $mean; S = $ss / $n; SD = [Math]::Sqrt($var / $n); N = $n }
}

function SEdge { param($img)
  # mean absolute luminance step across 4-neighbours: a crude "is there structure here" test.
  $tot = 0.0; $cnt = 0
  for ($yy = 1; $yy -lt $img.H - 1; $yy++) {
    for ($xx = 1; $xx -lt $img.W - 1; $xx++) {
      $c = $img.Px[$yy * $img.W + $xx]
      if ((UA $c) -lt 8) { continue }
      $l0 = ULum $c
      $l1 = ULum $img.Px[$yy * $img.W + $xx + 1]
      $l2 = ULum $img.Px[($yy + 1) * $img.W + $xx]
      $tot += [Math]::Abs($l1 - $l0) + [Math]::Abs($l2 - $l0)
      $cnt += 2
    }
  }
  if ($cnt -eq 0) { return 0.0 }
  return $tot / $cnt
}

function ClampD { param([double]$v, [double]$lo, [double]$hi) return [Math]::Max($lo, [Math]::Min($hi, $v)) }

# Grade luma and chroma SEPARATELY, once for the whole set.
#
# Why separate: the first build multiplied RGB around the set mean, which is a contrast stretch
# in RGB and therefore also stretched saturation - it hit the contrast target and overshot
# saturation to 0.50-0.65 against a 0.307 target. Correcting it afterwards by desaturating
# would then break contrast again. Solving the two channels independently converges in one
# pass and keeps each icon's relative value structure (which a per-icon auto-level destroys).
function SGradeLuma { param([hashtable]$map, [object]$names, [double]$targetL, [double]$targetSD)
  $sumN = 0; $sumL = 0.0
  $vals = New-Object System.Collections.Generic.List[double]
  foreach ($nm in $names) {
    $img = $map[$nm]
    for ($i = 0; $i -lt $img.Px.Length; $i++) {
      $c = $img.Px[$i]
      if ((UA $c) -lt 8) { continue }
      $l = ULum $c
      $sumL += $l; $sumN++; $vals.Add($l)
    }
  }
  if ($sumN -eq 0) { throw 'no opaque pixels to grade' }
  $meanL = $sumL / $sumN
  $var = 0.0
  foreach ($v in $vals) { $var += ($v - $meanL) * ($v - $meanL) }
  $sd = [Math]::Sqrt($var / $vals.Count)
  $conK = ClampD ($targetSD / [Math]::Max(0.001, $sd)) 0.80 2.00
  foreach ($nm in $names) {
    $img = $map[$nm]
    for ($i = 0; $i -lt $img.Px.Length; $i++) {
      $c = $img.Px[$i]
      $al = UA $c
      if ($al -lt 8) { continue }
      $l = ULum $c
      $dl = ($targetL + ($l - $meanL) * $conK) - $l
      $rr = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round((UR $c) + $dl)))
      $gg = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round((UG $c) + $dl)))
      $bb = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round((UB $c) + $dl)))
      $img.Px[$i] = (UArgb $al $rr $gg $bb)
    }
  }
  return @{ Con = $conK; FromL = $meanL; FromSD = $sd }
}

# Chroma: scale each pixel's offset from its own luminance. Luma is untouched by construction,
# so this cannot undo the contrast solve above.
function SMeasureSat { param([hashtable]$map, [object]$names)
  $sumS = 0.0; $sumN = 0
  foreach ($nm in $names) {
    $img = $map[$nm]
    for ($i = 0; $i -lt $img.Px.Length; $i++) {
      $c = $img.Px[$i]
      if ((UA $c) -lt 8) { continue }
      $rr = [double](UR $c); $gg = [double](UG $c); $bb = [double](UB $c)
      $mx = [Math]::Max($rr, [Math]::Max($gg, $bb)); $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
      if ($mx -le 0) { continue }
      $sumS += ($mx - $mn) / $mx; $sumN++
    }
  }
  if ($sumN -eq 0) { return 0.0 }
  return $sumS / $sumN
}
function SApplyChroma { param([hashtable]$map, [object]$names, [double]$k)
  foreach ($nm in $names) {
    $img = $map[$nm]
    for ($i = 0; $i -lt $img.Px.Length; $i++) {
      $c = $img.Px[$i]
      $al = UA $c
      if ($al -lt 8) { continue }
      $l = ULum $c
      $rr = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($l + ((UR $c) - $l) * $k)))
      $gg = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($l + ((UG $c) - $l) * $k)))
      $bb = [int][Math]::Max(0, [Math]::Min(255, [Math]::Round($l + ((UB $c) - $l) * $k)))
      $img.Px[$i] = (UArgb $al $rr $gg $bb)
    }
  }
}

# Two-pixel national rule on the bottom edge, matching the rest of the faction sheet.
function SBottomRule { param($img)
  $hh = $img.H; $ww = $img.W
  for ($xx = 0; $xx -lt $ww; $xx++) {
    $img.Px[($hh - 2) * $ww + $xx] = (UArgb 235 0 87 183)
    $img.Px[($hh - 1) * $ww + $xx] = (UArgb 235 255 215 0)
  }
}

# ------------------------------------------------------------------ build
$todo = @()
if ($Only.Trim().Length -gt 0) {
  foreach ($nm in ($Only -split ',')) { $t = $nm.Trim(); if ($t.Length -gt 0) { $todo += $t } }
} else {
  $todo = $script:IconOrder
}

$built = @{}
foreach ($nm in $todo) {
  if (-not $script:Subject.ContainsKey($nm)) { throw "unknown icon '$nm'" }
  $canvas = UImg $script:CanvasW $script:CanvasH 0
  $script:K = $script:CanvasW / [double]$script:CameoW
  DrawIcon $canvas $nm
  $built[$nm] = SDown2 $canvas
}

$gradeNote = 'partial build, not graded'
if ($Only.Trim().Length -eq 0) {
  $gl = SGradeLuma $built $todo $TargetL $TargetSD
  # solve chroma: measure, scale, measure, correct (HSV sat is not exactly linear in k)
  $s0 = SMeasureSat $built $todo
  $k = ClampD ($TargetS / [Math]::Max(0.001, $s0)) 0.50 2.60
  SApplyChroma $built $todo $k
  $s1 = SMeasureSat $built $todo
  if ($s1 -gt 0.001) {
    $k2 = ClampD ($k * ($TargetS / $s1)) 0.50 2.60
    SApplyChroma $built $todo ($k2 / $k)
    $k = $k2
  }
  $gradeNote = ("luma contrast x{0:N3} (from L={1:N1} SD={2:N1}); chroma x{3:N3} (from S={4:N3})" -f $gl.Con, $gl.FromL, $gl.FromSD, $k, $s0)
}
foreach ($nm in $todo) {
  CGrain $built[$nm] 3.0 (31 + $nm.Length)
  SBottomRule $built[$nm]
}
"grade: $gradeNote"

# ------------------------------------------------------------------ pack
$sheet = UImg $SheetSize $SheetSize (UArgb 255 9 11 13)
$rects = @{}
for ($i = 0; $i -lt $todo.Count; $i++) {
  $nm = $todo[$i]
  $col = $i % $CellsPerRow
  $row = [int][Math]::Floor($i / $CellsPerRow)
  $dx = 1 + $col * 62
  $dy = 1 + $row * 50
  $img = $built[$nm]
  for ($yy = 0; $yy -lt $img.H; $yy++) {
    for ($xx = 0; $xx -lt $img.W; $xx++) {
      $c = $img.Px[$yy * $img.W + $xx]
      if ((UA $c) -lt 8) { continue }
      USet $sheet ($dx + $xx) ($dy + $yy) $c
    }
  }
  $rects[$nm] = @{ L = $dx; T = $dy; R = $dx + $img.W; B = $dy + $img.H }
}
New-Item -ItemType Directory -Force $OutDir | Out-Null
$bytes = WriteTga32 (Join-Path $OutDir $SheetName) $SheetSize $SheetSize $sheet.Px
"wrote $SheetName  ${SheetSize}x${SheetSize}  $bytes bytes  ($($todo.Count) icons)"

# ------------------------------------------------------------------ INI fragment (single source)
# This tool does NOT write UkraineMappedImages.INI - UiWriteIni.ps1 is its single writer.
# Instead it emits a FRAGMENT here, which UiWriteIni.ps1 appends. That keeps one writer for
# the live INI and one definition per image name:
#   tools\BuildUkrSci60.ps1  ->  mod\work\ui\sci60-mappedimages.ini  ->  UkraineMappedImages.INI
# The fragment lives outside mod\uk\, so it never ships (CheckShipHygiene).
if ($Only.Trim().Length -eq 0 -and -not $NoIni) {
  $fragPath = 'C:\Users\libby\Default Project\mod\work\ui\sci60-mappedimages.ini'
  $body = New-Object System.Collections.Generic.List[string]
  $body.Add('; ===== SCI60-BEGIN (generated by tools\BuildUkrSci60.ps1) =====')
  $body.Add('; Drawn 60x48 science / upgrade / unit cameos. This is the SINGLE definition of each')
  $body.Add('; of these names in the whole overlay - see IniSanity.ps1.')
  $body.Add('; Sheet ' + $SheetName + ' is ' + $SheetSize + 'x' + $SheetSize + ', 60x48 cells on the base-grid 62/50 pitch.')
  $body.Add('')
  foreach ($nm in $script:IconOrder) {
    $rr = $rects[$nm]
    $body.Add('; ' + $script:Subject[$nm])
    $body.Add("MappedImage $nm")
    $body.Add('  Texture = ' + $SheetName)
    $body.Add("  TextureWidth = $SheetSize")
    $body.Add("  TextureHeight = $SheetSize")
    $body.Add("  Coords = Left:$($rr.L) Top:$($rr.T) Right:$($rr.R) Bottom:$($rr.B)")
    $body.Add('  Status = NONE')
    $body.Add('End')
    $body.Add('')
  }
  $body.Add('; ===== SCI60-END =====')
  $body.Add('')
  [System.IO.File]::WriteAllLines($fragPath, $body, (New-Object System.Text.UTF8Encoding($false)))
  "wrote fragment $fragPath  ($($script:IconOrder.Count) MappedImage blocks)"
}

# ------------------------------------------------------------------ metrics
$sumL = 0.0; $sumS = 0.0; $sumD = 0.0; $sumE = 0.0
"`nname                          L      S      SD    edge"
foreach ($nm in $todo) {
  $st = SStats $built[$nm]
  $ed = SEdge $built[$nm]
  $sumL += $st.L; $sumS += $st.S; $sumD += $st.SD; $sumE += $ed
  "{0,-27} {1,6:N1} {2,6:N3} {3,6:N1} {4,7:N2}" -f $nm, $st.L, $st.S, $st.SD, $ed
}
$n = $todo.Count
"`nSET MEAN   L={0:N1}  S={1:N3}  SD={2:N1}  edge={3:N2}" -f ($sumL / $n), ($sumS / $n), ($sumD / $n), ($sumE / $n)
"BASE ICON-CLASS TARGET (measured, tools\UiIconClassStats.ps1): L=130.4 S=0.307 SD=64.1"
"delta      dL={0:N1}  dS={1:N3}  dSD={2:N1}" -f (($sumL / $n) - 130.4), (($sumS / $n) - 0.307), (($sumD / $n) - 64.1)

# ------------------------------------------------------------------ preview
function SaveContactSheet { param([hashtable]$map, [object[]]$names, [string]$path, [int]$scale, [int]$cols)
  $pad = 10
  $labelH = 26
  $cellW = $script:CameoW * $scale
  $cellH = $script:CameoH * $scale
  $rows = [int][Math]::Ceiling($names.Count / [double]$cols)
  $sheetW = $cols * ($cellW + $pad) + $pad
  $sheetH = $rows * ($cellH + $labelH + $pad) + $pad + 28
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$sheetW, [int]$sheetH)
  $gr = [System.Drawing.Graphics]::FromImage($bmp)
  $gr.Clear([System.Drawing.Color]::FromArgb(255, 26, 28, 32))
  $gr.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
  $gr.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
  $fTitle = New-Object System.Drawing.Font -ArgumentList @('Consolas', 12, [System.Drawing.FontStyle]::Bold)
  $fLabel = New-Object System.Drawing.Font -ArgumentList @('Consolas', 8)
  $brTitle = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 236, 238, 230))
  $brLabel = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 196, 200, 192))
  $brIndex = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 215, 0))
  $gr.DrawString("ukr_ui_sci60.tga  -  drawn 60x48 science / upgrade / unit cameos  -  ${scale}x", $fTitle, $brTitle, 10, 8)
  for ($i = 0; $i -lt $names.Count; $i++) {
    $nm = $names[$i]
    $img = $map[$nm]
    $cx0 = $pad + ($i % $cols) * ($cellW + $pad)
    $cy0 = 28 + $pad + [int][Math]::Floor($i / $cols) * ($cellH + $labelH + $pad)
    $cell = New-Object System.Drawing.Bitmap -ArgumentList @([int]$img.W, [int]$img.H)
    for ($yy = 0; $yy -lt $img.H; $yy++) {
      for ($xx = 0; $xx -lt $img.W; $xx++) {
        $c = $img.Px[$yy * $img.W + $xx]
        $cell.SetPixel($xx, $yy, [System.Drawing.Color]::FromArgb((UA $c), (UR $c), (UG $c), (UB $c)))
      }
    }
    $gr.DrawImage($cell, $cx0, $cy0, $cellW, $cellH)
    $pen = New-Object System.Drawing.Pen -ArgumentList ([System.Drawing.Color]::FromArgb(255, 70, 74, 80))
    $gr.DrawRectangle($pen, $cx0, $cy0, $cellW, $cellH)
    $pen.Dispose()
    $gr.DrawString(("{0}. {1}" -f ($i + 1), $nm), $fLabel, $brIndex, $cx0, ($cy0 + $cellH + 2))
    $sub = $script:Subject[$nm]
    if ($sub.Length -gt 44) { $sub = $sub.Substring(0, 44) + '...' }
    $gr.DrawString($sub, $fLabel, $brLabel, $cx0, ($cy0 + $cellH + 13))
    $cell.Dispose()
  }
  New-Item -ItemType Directory -Force (Split-Path $path -Parent) | Out-Null
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $gr.Dispose(); $bmp.Dispose()
  "wrote preview $path  (${sheetW}x${sheetH})"
}

SaveContactSheet $built $todo (Join-Path $PreviewDir 'ukr_sci60_sheet_4x.png') 4 6
SaveContactSheet $built $todo (Join-Path $PreviewDir 'ukr_sci60_strip_1x.png') 1 8
"done"
