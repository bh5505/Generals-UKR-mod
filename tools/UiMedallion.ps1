# UiMedallion.ps1 - build Ukrainian general medallions to replace the GLA general badges.
#
# WHAT THE BASE ART ACTUALLY IS (verified by cropping SCGenChallengeSelect512_001.tga and
# looking at it, mod\work\ui\crop\med_gla.png / med_tox.png):
#   Each medallion is a 40x40 disc, transparent outside the disc, with a coloured bevel rim and
#   an inner emblem. The three STATES are not three emblems: they are the SAME emblem in three
#   finishes -
#     _slvr  = silver/steel disc
#     _blue  = silver disc on a blue glow (the "highlight" state)
#     _orng  = bronze/amber disc on an orange glow (the "selected" state)
#   So the correct job is not "design three badges", it is "replace the emblem in the middle and
#   re-key the metal to gold/blue-brass so it stops reading as a GLA general award".
#
# GEOMETRY BUDGET (this is the whole design constraint):
#   The disc is 40x40. A usable emblem is about 24 px tall. heraldry.md measured that a Grade-A
#   tryzub needs >= 20 px of glyph height to hold its nine counters, and that the tryzub's
#   aspect is 0.61. So a 24 px glyph is 15 px wide - it fits, and it is legal. We render at
#   Grade A and let it be a little tight rather than using the wrong glyph shape.
param(
  [string]$BaseTexDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview',
  [int]$Size = 40
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

# The medallion sets we must replace, and who they belong to.
# Zelenskyy  <- ToxinGeneral_*   (because FactionUkraineZelenskyy points at GLA_Toxin)
# Hrom       <- StealthGeneral_*
# Melnyk     <- DemoGeneral_*
# Ukraine    <- GLAGeneral_*
$sets = @(
  @{ Prefix = 'UkrGeneral';  Name = 'Ukraine (faction)' },
  @{ Prefix = 'UkrZelGeneral'; Name = 'Zelenskyy' },
  @{ Prefix = 'UkrHromGeneral'; Name = 'Hrom' },
  @{ Prefix = 'UkrMelnykGeneral'; Name = 'Melnyk' }
)
$states = @('slvr', 'blue', 'orng')

# Draw one medallion at $Size px. $state picks the metal + glow.
function MakeMedallion([int]$size, [string]$state, [string]$seedText) {
  $img = UImg $size $size 0
  $c = $size / 2.0
  $R = $size / 2.0
  $rimW = [Math]::Max(1.5, $size * 0.075)

  # ---- finish table
  # Each trio is (dark bevel, mid metal, bright metal). Deliberately NOT GLA's bronze-green:
  # we use a cool steel and a blue-brass, the two metals that read as Ukrainian state metalwork.
  switch ($state) {
    'slvr' { $dark = UArgb 255 58 64 72;  $mid = UArgb 255 132 140 150; $hi = UArgb 255 206 212 218; $glow = 0 }
    'blue' { $dark = UArgb 255 26 52 96;  $mid = UArgb 255 108 132 178; $hi = UArgb 255 196 212 240; $glow = 70 }
    'orng' { $dark = UArgb 255 92 66 18;  $mid = UArgb 255 176 138 54;  $hi = UArgb 255 240 214 130; $glow = 70 }
  }

  # ---- outer glow (the state halo, as in the base art)
  if ($glow -gt 0) {
    $gcol = if ($state -eq 'blue') { UArgb 0 40 90 200 } else { UArgb 0 220 140 30 }
    for ($k = 10; $k -ge 1; $k--) {
      $a = [int]($glow * (1.0 - $k / 11.0) * 0.55)
      if ($a -le 0) { continue }
      UDisc $img $c $c ($R - 0.5 + $k * 0.9) (UArgb $a (UR $gcol) (UG $gcol) (UB $gcol))
    }
  }

  # ---- disc body, lit from upper-left
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      $d = [Math]::Sqrt([Math]::Pow($x + 0.5 - $c, 2) + [Math]::Pow($y + 0.5 - $c, 2))
      $cov = $R - 0.5 - $d
      if ($cov -le 0) { continue }
      # radial + directional shading
      $nx = ($x + 0.5 - $c) / $R
      $ny = ($y + 0.5 - $c) / $R
      $l = 0.62 - 0.42 * ($nx * 0.55 + $ny * 0.75)
      $l = [Math]::Max(0.08, [Math]::Min(1.0, $l))
      $col = UMix $dark $hi $l
      UBlend $img $x $y (UArgb ([int](255 * [Math]::Min(1.0, $cov))) (UR $col) (UG $col) (UB $col))
    }
  }
  # ---- bevel rim: bright top-left arc, dark bottom-right arc
  $rr = $R - $rimW / 2.0 - 0.5
  for ($k = 0; $k -lt 360; $k += 2) {
    $rad = $k * [Math]::PI / 180.0
    $px = $c + [Math]::Cos($rad) * $rr
    $py = $c + [Math]::Sin($rad) * $rr
    $facing = [Math]::Cos($rad + [Math]::PI * 0.75)   # lit side = up-left
    $col = if ($facing -gt 0) { $hi } else { $dark }
    URing $img $c $c ($rr + $rimW / 2.0) $rimW $col
    break
  }
  URing $img $c $c ($R - 0.4) $rimW $mid
  # lit and shadow arcs over the mid rim
  for ($k = 0; $k -le 200; $k++) {
    $a0 = [Math]::PI * 1.02 + ($k / 200.0) * [Math]::PI * 0.72
    $a1 = $a0 + 0.02
    $x0 = $c + [Math]::Cos($a0) * $rr; $y0 = $c + [Math]::Sin($a0) * $rr
    $x1 = $c + [Math]::Cos($a1) * $rr; $y1 = $c + [Math]::Sin($a1) * $rr
    ULine $img $x0 $y0 $x1 $y1 ([Math]::Max(1.0, $rimW * 0.55)) $hi
  }
  for ($k = 0; $k -le 200; $k++) {
    $a0 = [Math]::PI * 0.10 + ($k / 200.0) * [Math]::PI * 0.70
    $a1 = $a0 + 0.02
    $x0 = $c + [Math]::Cos($a0) * $rr; $y0 = $c + [Math]::Sin($a0) * $rr
    $x1 = $c + [Math]::Cos($a1) * $rr; $y1 = $c + [Math]::Sin($a1) * $rr
    ULine $img $x0 $y0 $x1 $y1 ([Math]::Max(1.0, $rimW * 0.55)) $dark
  }

  # ---- inner field: a dark blue disc, so the gold trident has a legal field (never blue-on-blue)
  $innerR = $R - $rimW - $size * 0.055
  UDisc $img $c $c $innerR (UArgb 255 (UR $script:UkrBlue) (UG $script:UkrBlue) (UB $script:UkrBlue))
  # darken the inner field at the bottom for a domed look
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      $d = [Math]::Sqrt([Math]::Pow($x + 0.5 - $c, 2) + [Math]::Pow($y + 0.5 - $c, 2))
      if ($d -gt $innerR) { continue }
      $t = [Math]::Max(0.0, (($y + 0.5 - $c) / $innerR))
      if ($t -le 0) { continue }
      UBlend $img $x $y (UArgb ([int](90 * $t * $t)) 0 6 18)
    }
  }

  # ---- THE GLYPH. 24 px at 40 px disc = the largest legal Grade A that still leaves clear space.
  $glyphH = [int][Math]::Round($size * 0.68)
  if ($glyphH -lt 12) { $glyphH = 12 }
  # UTridentAny picks the literal Grade-A asset at >=20px and the explicit three-tooth
  # reduction below that. At 40px disc the glyph is 27px, so this is the Grade A path.
  $gold = UArgb 255 255 215 0
  UTridentAny $img $c ($c + $size * 0.02) $glyphH $gold

  # ---- a single specular highlight on the metal, upper-left. Sells it as a struck medal.
  UDisc $img ($c - $R * 0.34) ($c - $R * 0.40) ($R * 0.16) (UArgb 60 255 255 255)
  return $img
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
New-Item -ItemType Directory -Force $PreviewDir | Out-Null

$sheetW = $Size * 3 + 8; $sheetH = $Size * $sets.Count + 8
$sheet = New-Object System.Drawing.Bitmap -ArgumentList @([int]($sheetW * 4), [int]($sheetH * 4))
$gfx = [System.Drawing.Graphics]::FromImage($sheet)
$gfx.Clear([System.Drawing.Color]::FromArgb(255, 18, 18, 22))

$report = @()
$ri = 0
foreach ($s in $sets) {
  $ci = 0
  foreach ($st in $states) {
    $img = MakeMedallion $Size $st $s.Prefix
    $name = "$($s.Prefix)_$st"
    $bytes = WriteTga32 (Join-Path $OutDir "ukr_ui_$name.tga") $img.W $img.H $img.Px
    $report += [pscustomobject]@{ Name = $name; File = "ukr_ui_$name.tga"; Bytes = $bytes }
    # into the sheet
    for ($y = 0; $y -lt $Size; $y++) {
      for ($x = 0; $x -lt $Size; $x++) {
        $cc = $img.Px[$y * $Size + $x]
        $aa = UA $cc
        if ($aa -eq 0) { continue }
        $col = [System.Drawing.Color]::FromArgb($aa, (UR $cc), (UG $cc), (UB $cc))
        $br = New-Object System.Drawing.SolidBrush -ArgumentList $col
        $ox = ($ci * $Size + 4) * 4; $oy = ($ri * $Size + 4) * 4
        $gfx.FillRectangle($br, ($ox + $x * 4), ($oy + $y * 4), 4, 4)
        $br.Dispose()
      }
    }
    $ci++
  }
  $ri++
}
$gfx.Dispose()
$sheet.Save((Join-Path $PreviewDir 'ukr_medallions.png'), [System.Drawing.Imaging.ImageFormat]::Png)
$sheet.Dispose()

$report | ForEach-Object { "{0,-22} -> {1,-30} {2} bytes" -f $_.Name, $_.File, $_.Bytes }
"preview: $PreviewDir\ukr_medallions.png"
