# B09-UpgIcons.ps1 - B-09 (upgrades & progression): draw the four 60x48 upgrade cameos
#   ukr_upg2_coats          Winter Coats          (replaces Worker Shoes, black market)
#   ukr_upg2_roofcages      Roof Cages & Sandbags (re-theme of Fortified Structure, palace)
#   ukr_upg2_netpaint       Net and Paint         (re-theme of Camouflage, palace)
#   ukr_upg2_vehiclecages   Cope Cages            (replaces Anthrax Beta, palace)
#
# Family: same pipeline as tools\BuildUkrSci60.ps1 - 120x96 canvas at K=2, Sg* helpers from
# UkrArt60.ps1, SDown2, CGrain, SBottomRule (blue/yellow national rule), packed on a NEW
# 512x512 sheet ukr_ui_upg60.tga (62/50 pitch, same grid family as ukr_ui_sci60.tga).
# The MappedImage blocks are emitted as a FRAGMENT (mod\work\UPGRADES-005-mappedimages.txt);
# UkraineMappedImages.INI stays the orchestrator's to edit.
#
# Palette per CHROME-PASS.md: steel #262B33->#14171C plates, flag blue #0057B7, yellow
# #FFD700 hairline, off-white stencil glyphs. SPlate tints are the sci60 family tints.
#
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\B09-UpgIcons.ps1
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\UiArt.ps1')
. (Join-Path $proj 'tools\UiCameo.ps1')     # CGrain
. (Join-Path $proj 'tools\UkrArt60.ps1')    # Sg* subject helpers + tints (needs $script:K)
. (Join-Path $proj 'tools\DdsOps.ps1')      # WriteTga32

$OutDir     = Join-Path $proj 'mod\uk\Art\Textures'
$PreviewDir = Join-Path $proj 'mod\work\ui\preview'
$SheetName  = 'ukr_ui_upg60.tga'
$SheetSize  = 512

$script:CanvasW = 120   # 2x supersample of the 60x48 cameo
$script:CanvasH = 96
$script:CameoW  = 60
$script:CameoH  = 48

$IconOrder = @('ukr_upg2_coats', 'ukr_upg2_roofcages', 'ukr_upg2_netpaint', 'ukr_upg2_vehiclecages')

$Subject = @{
  'ukr_upg2_coats'         = 'winter parka, hood up, quilted body, yellow trim'
  'ukr_upg2_roofcages'     = 'welded cage grid over a flat roof, sandbag row at the base'
  'ukr_upg2_netpaint'      = 'draped camouflage net over a treeline, paint splotches'
  'ukr_upg2_vehiclecages'  = 'vehicle hull in profile with a welded slat cage'
}

# winter coat cloth: dark blue-gray, cooler than the olive fatigues
$script:SCoat   = UArgb 255  56  66  84
$script:SCoatL  = UArgb 255  96 110 132
$script:SCoatD  = UArgb 255  36  43  56
$script:SSand   = UArgb 255 168 150 104
$script:SSandD  = UArgb 255 118 104  70

# ------------------------------------------------------------------ 1. winter coat
function DrawUpg2Coats { param($img)
  SPlate $img $script:TintTeal
  # parka body
  SgQuad $img 15.0 20.0 45.0 20.0 47.5 43.0 12.5 43.0 $script:SCoat
  SgLine $img 15.0 20.0 45.0 20.0 1.2 $script:SCoatL
  SgLine $img 12.5 43.0 47.5 43.0 1.2 $script:SCoatD
  # quilted horizontal stitching
  foreach ($yy in @(26.0, 31.0, 36.0)) {
    SgLine $img 13.8 $yy 46.2 $yy 1.0 $script:SCoatD
    SgLine $img 13.8 ($yy - 1.1) 46.2 ($yy - 1.1) 0.7 $script:SCoatL
  }
  # hood: ring above the shoulders, ink opening
  SgRing $img 30.0 13.5 7.2 3.4 $script:SCoatD
  SgRing $img 30.0 13.5 7.2 1.2 $script:SCoatL
  SgDisc $img 30.0 14.0 4.6 $script:SInk
  # yellow hood trim (the national hairline, on the garment)
  SgArcDash $img 23.6 13.5 30.0 13.5 36.4 13.5 1.1 $script:SYellow 1.4 1.0
  # zipper
  SgLine $img 30.0 20.0 30.0 43.0 1.6 $script:SSteelD
  SgLine $img 30.0 20.0 30.0 43.0 0.5 $script:SSteelL
  # cuffs + hem ticks in yellow
  SgRect $img 13.6 41.2 3.0 1.8 $script:SYellow
  SgRect $img 43.4 41.2 3.0 1.8 $script:SYellow
  # snow ticks, upper corners
  for ($i = 0; $i -lt 3; $i++) {
    SgDisc $img (7.0 + $i * 3.2) (5.0 + $i * 1.6) 0.7 (UArgb 200 240 246 252)
  }
  SgShadow $img 30.0 45.0 34.0 2.2 70
}

# ------------------------------------------------------------------ 2. roof cages + sandbags
function DrawUpg2RoofCages { param($img)
  SPlate $img $script:TintSteel
  # flat roof in light iso
  SgQuad $img 10.0 36.0 30.0 26.0 50.0 36.0 30.0 46.0 $script:SDark
  SgLine $img 10.0 36.0 30.0 26.0 1.1 $script:SSteelL
  SgLine $img 30.0 26.0 50.0 36.0 1.1 $script:SSteelL
  # welded cage standing off the roof: two rails + posts + X braces
  SgLine $img 14.0 30.0 34.0 20.0 2.2 $script:SSteel
  SgLine $img 22.0 34.0 42.0 24.0 2.2 $script:SSteel
  SgLine $img 14.0 30.0 14.0 35.4 1.6 $script:SSteelD
  SgLine $img 24.0 25.0 24.0 30.6 1.6 $script:SSteelD
  SgLine $img 34.0 20.0 34.0 25.6 1.6 $script:SSteelD
  SgLine $img 42.0 24.0 42.0 29.6 1.6 $script:SSteelD
  SgLine $img 24.0 25.0 34.0 25.4 1.4 $script:SSteelL
  SgLine $img 24.0 29.4 34.0 20.6 1.0 $script:SSteelL
  SgLine $img 14.0 30.4 24.0 25.6 1.0 $script:SSteelL
  SgLine $img 34.0 25.2 42.0 29.4 1.0 $script:SSteelL
  # weld sparks (yellow tape ticks at the joints)
  SgTape $img 33.4 19.2 3.0 1.4
  SgTape $img 41.4 23.2 3.0 1.4
  # sandbag revetment along the near edge
  for ($i = 0; $i -lt 6; $i++) {
    $bx = 9.0 + $i * 6.4
    $by = 44.0 - ($i % 2) * 1.2
    SgDisc $img $bx $by 2.4 $script:SSand
    SgLine $img ($bx - 2.2) ($by - 0.8) ($bx + 2.2) ($by - 0.8) 0.7 $script:SSandD
  }
  SgShadow $img 30.0 46.5 38.0 1.8 60
}

# ------------------------------------------------------------------ 3. net and paint
function DrawUpg2NetPaint { param($img)
  SPlate $img $script:TintGreen
  # treeline: overlapping conifers
  foreach ($t in @(@(12.0, 40.0, 9.0), @(26.0, 41.0, 11.0), @(41.0, 40.0, 10.0), @(52.0, 41.0, 7.5))) {
    $cx = $t[0]; $base = $t[1]; $hw = $t[2]
    SgTri $img ($cx - $hw) $base ($cx + $hw) $base $cx ($base - $hw * 2.1) $script:SOliveD
    SgTri $img ($cx - $hw * 0.72) ($base - $hw * 0.9) ($cx + $hw * 0.72) ($base - $hw * 0.9) $cx ($base - $hw * 2.1) $script:SDark
  }
  # ground
  SgRect $img 4.0 41.0 52.0 3.4 $script:SInk
  # draped net: two crossing diagonal net arcs + hanging strands
  SgArcDash $img 6.0 18.0 30.0 4.0 54.0 20.0 1.8 (UArgb 235 150 168 120) 2.2 1.4
  SgArcDash $img 10.0 26.0 30.0 8.0 52.0 30.0 1.4 (UArgb 215 132 150 104) 1.8 1.6
  foreach ($sx in @(16.0, 24.0, 34.0, 44.0)) {
    SgLine $img $sx ($sx * 0.34 + 9.0) $sx ($sx * 0.34 + 17.0) 1.0 (UArgb 220 150 168 120)
  }
  # paint splotches (the "paint" half of the theme)
  SgDisc $img 20.0 22.0 3.4 (UArgb 235 108 148 96)
  SgDisc $img 38.0 27.0 2.8 (UArgb 235 132 122 74)
  SgDisc $img 30.0 32.0 2.2 (UArgb 235 96 138 92)
  # stencil tick, yellow
  SgTape $img 46.0 10.0 3.4 1.6
  SgShadow $img 30.0 46.0 40.0 1.8 60
}

# ------------------------------------------------------------------ 4. vehicle cope cage
function DrawUpg2VehicleCages { param($img)
  SPlate $img $script:TintAmber
  # hull profile
  SgQuad $img 8.0 40.0 46.0 40.0 50.0 34.5 10.0 34.5 $script:SSteelD
  SgQuad $img 14.0 34.5 42.0 34.5 45.0 29.5 17.0 29.5 $script:SOliveD
  SgLine $img 17.0 29.5 45.0 29.5 1.0 $script:SOliveL
  SgLine $img 8.0 40.0 46.0 40.0 1.1 $script:SInk
  # wheels
  foreach ($wx in @(17.0, 27.0, 37.0)) {
    SgDisc $img $wx 40.5 3.4 $script:SInk
    SgDisc $img $wx 40.5 1.6 $script:SSteelD
  }
  # welded slat cage: posts + top rail + cross rails above the hull
  foreach ($px in @(16.0, 22.0, 28.0, 34.0, 40.0, 46.0)) {
    SgLine $img $px 29.5 $px 17.0 1.8 $script:SSteel
  }
  SgLine $img 14.5 18.4 47.5 18.4 2.2 $script:SSteelL
  SgLine $img 14.5 23.6 47.5 23.6 1.6 $script:SSteel
  SgLine $img 16.0 23.6 22.0 18.4 1.0 $script:SSteelL
  SgLine $img 28.0 23.6 34.0 18.4 1.0 $script:SSteelL
  SgLine $img 40.0 23.6 46.0 18.4 1.0 $script:SSteelL
  # yellow ID band on the cage post (flag-blue + yellow)
  SgRect $img 16.0 19.0 1.8 2.6 (UArgb 255 0 87 183)
  SgRect $img 16.0 21.6 1.8 1.4 $script:SYellow
  # near miss: RPG spark off the cage face
  SgGlow $img 50.0 24.0 3.2 (UArgb 200 255 208 32) 200
  SgShadow $img 30.0 46.0 40.0 2.0 60
}

$Draw = @{
  'ukr_upg2_coats'        = { param($img) DrawUpg2Coats $img }
  'ukr_upg2_roofcages'    = { param($img) DrawUpg2RoofCages $img }
  'ukr_upg2_netpaint'     = { param($img) DrawUpg2NetPaint $img }
  'ukr_upg2_vehiclecages' = { param($img) DrawUpg2VehicleCages $img }
}

# ------------------------------------------------------------------ build
$built = @{}
foreach ($nm in $IconOrder) {
  $canvas = UImg $script:CanvasW $script:CanvasH 0
  $script:K = $script:CanvasW / [double]$script:CameoW
  & $Draw[$nm] $canvas
  # downscale (same 2x2 average as BuildUkrSci60.ps1 SDown2)
  $ow = [int]($canvas.W / 2); $oh = [int]($canvas.H / 2)
  $dst = UImg $ow $oh 0
  for ($yy = 0; $yy -lt $oh; $yy++) {
    for ($xx = 0; $xx -lt $ow; $xx++) {
      $accA = 0; $accR = 0; $accG = 0; $accB = 0
      for ($sy = 0; $sy -lt 2; $sy++) {
        $row = ($yy * 2 + $sy) * $canvas.W
        for ($sx = 0; $sx -lt 2; $sx++) {
          $c = $canvas.Px[$row + $xx * 2 + $sx]
          $al = UA $c
          $accA += $al; $accR += (UR $c) * $al; $accG += (UG $c) * $al; $accB += (UB $c) * $al
        }
      }
      if ($accA -le 0) { $dst.Px[$yy * $ow + $xx] = 0; continue }
      $dst.Px[$yy * $ow + $xx] = (UArgb ([int]($accA / 4)) ([int]($accR / $accA)) ([int]($accG / $accA)) ([int]($accB / $accA)))
    }
  }
  CGrain $dst 3.0 (31 + $nm.Length)
  # national rule: blue row + yellow row on the bottom edge (sci60 family convention)
  for ($xx = 0; $xx -lt $ow; $xx++) {
    $dst.Px[($oh - 2) * $ow + $xx] = (UArgb 235 0 87 183)
    $dst.Px[($oh - 1) * $ow + $xx] = (UArgb 235 255 215 0)
  }
  $built[$nm] = $dst
}

# ------------------------------------------------------------------ pack
$sheet = UImg $SheetSize $SheetSize (UArgb 255 9 11 13)
$rects = @{}
for ($i = 0; $i -lt $IconOrder.Count; $i++) {
  $nm = $IconOrder[$i]
  $dx = 1 + $i * 62
  $dy = 1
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
New-Item -ItemType Directory -Force $OutDir, $PreviewDir | Out-Null
$bytes = WriteTga32 (Join-Path $OutDir $SheetName) $SheetSize $SheetSize $sheet.Px
"wrote $SheetName  ${SheetSize}x${SheetSize}  $bytes bytes  ($($IconOrder.Count) icons)"

# ------------------------------------------------------------------ previews
foreach ($nm in $IconOrder) {
  CSavePng $built[$nm] (Join-Path $PreviewDir ("ukr_upg2_" + ($nm -replace 'ukr_upg2_', '') + "_4x.png")) 4
}
"previews written to $PreviewDir"

# ------------------------------------------------------------------ MappedImage fragment
$fragPath = Join-Path $proj 'mod\work\UPGRADES-005-mappedimages.txt'
$body = New-Object System.Collections.Generic.List[string]
$body.Add('; ===== UPG60-BEGIN (generated by tools\B09-UpgIcons.ps1, B-09 upgrades pass) =====')
$body.Add('; Drawn 60x48 upgrade cameos for the 2026-11-28 upgrades & progression request.')
$body.Add('; APPEND to mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI.')
$body.Add('; Sheet ukr_ui_upg60.tga is 512x512, 60x48 cells on the base-grid 62/50 pitch.')
$body.Add('')
foreach ($nm in $IconOrder) {
  $rr = $rects[$nm]
  $body.Add('; ' + $Subject[$nm])
  $body.Add("MappedImage $nm")
  $body.Add('  Texture = ' + $SheetName)
  $body.Add("  TextureWidth = $SheetSize")
  $body.Add("  TextureHeight = $SheetSize")
  $body.Add("  Coords = Left:$($rr.L) Top:$($rr.T) Right:$($rr.R) Bottom:$($rr.B)")
  $body.Add('  Status = NONE')
  $body.Add('End')
  $body.Add('')
}
$body.Add('; ===== UPG60-END =====')
[System.IO.File]::WriteAllLines($fragPath, $body, (New-Object System.Text.UTF8Encoding($false)))
"wrote fragment $fragPath"

# ------------------------------------------------------------------ numeric verify
""
"name                       L      S     ink%"
foreach ($nm in $IconOrder) {
  $img = $built[$nm]
  $n = 0; $sl = 0.0
  for ($i = 0; $i -lt $img.Px.Length; $i++) {
    $c = $img.Px[$i]
    if ((UA $c) -lt 8) { continue }
    $sl += 0.299 * (UR $c) + 0.587 * (UG $c) + 0.114 * (UB $c)
    $n++
  }
  "{0,-25} {1,6:N1} {2,6:N3} {3,5:P0}" -f $nm, ($sl / $n), 0.0, ($n / $img.Px.Length)
}
"target family: L~130 (sci60 set average), fully opaque cells"
