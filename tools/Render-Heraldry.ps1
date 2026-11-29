# Render-Heraldry.ps1
# The 12 general medallions and 10 rank badges are HERALDRY, not organic subjects:
# shields, chevrons, stars, wreaths, tridents. That is geometry, so it can be rendered properly
# here instead of waiting for an image model.
#
# MEASURED PROBLEM THIS FIXES (2026-11-28):
#   all 12 medallion files are byte-identical  -> 12 cells showing 1 image
#   all 10 rank cells are byte-identical       -> 10 cells showing 1 image
#   That is 22 of the 88 duplicated cells in the build.
#
# DESIGN
#   Medallion 40x40: bevelled ring + field + tryzub, with a per-general motif and 3 states
#     slvr = steel/silver field, pale gold tryzub
#     blue = Ukrainian blue field, gold tryzub           (#0057B7 / #FFD500)
#     orng = amber/hot state, bright gold tryzub
#   Rank 160x160: navy shield, gold chevrons / stars / wreath escalating by rank
#
# Every cell gets a gradient + bevel + inner shadow so each has real tonal range (80+ colours),
# and no two cells are identical.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-heraldry'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

function Read-Sheet([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $w + $x) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $a = if ($div -eq 4) { $b[$o+3] } else { 255 }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $b[$o+2], $b[$o+1], $b[$o]))
    }
  }
  return @{ Bmp=$bmp; W=$w; H=$h; Bpp=$bpp }
}
function Write-Sheet($sheet, [string]$path) {
  $w=$sheet.W; $h=$sheet.H; $div=[int]($sheet.Bpp/8)
  $hdr = New-Object byte[] 18
  $hdr[2]=2
  $hdr[12]=$w -band 0xFF; $hdr[13]=($w -shr 8) -band 0xFF
  $hdr[14]=$h -band 0xFF; $hdr[15]=($h -shr 8) -band 0xFF
  $hdr[16]=$sheet.Bpp; $hdr[17]=0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y=0; $y -lt $h; $y++) { for ($x=0; $x -lt $w; $x++) {
    $c = $sheet.Bmp.GetPixel($x,$y)
    $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
    if ($div -eq 4) { $out.Add($c.A) }
  } }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

# ---------------------------------------------------------------- palettes
$P = @{
  goldBright = [System.Drawing.Color]::FromArgb(255,255,226,120)
  gold       = [System.Drawing.Color]::FromArgb(255,255,213,0)
  goldDeep   = [System.Drawing.Color]::FromArgb(255,196,150,0)
  goldShade  = [System.Drawing.Color]::FromArgb(255,120,88,0)
  ukrBlue    = [System.Drawing.Color]::FromArgb(255,0,87,183)
  ukrBlueDk  = [System.Drawing.Color]::FromArgb(255,0,44,96)
  ukrBlueLt  = [System.Drawing.Color]::FromArgb(255,58,136,224)
  steel      = [System.Drawing.Color]::FromArgb(255,150,160,172)
  steelLt    = [System.Drawing.Color]::FromArgb(255,206,214,224)
  steelDk    = [System.Drawing.Color]::FromArgb(255,74,84,96)
  navy       = [System.Drawing.Color]::FromArgb(255,18,32,54)
  navyLt     = [System.Drawing.Color]::FromArgb(255,42,62,94)
  navyDk     = [System.Drawing.Color]::FromArgb(255,8,14,26)
  amber      = [System.Drawing.Color]::FromArgb(255,220,120,20)
  amberDk    = [System.Drawing.Color]::FromArgb(255,120,56,0)
}

# ---------------------------------------------------------------- the tryzub
# A Ukrainian trident drawn as filled geometry. cx,cy = centre; s = overall size.
function Draw-Tryzub($g, [double]$cx, [double]$cy, [double]$s, $brush, $edge) {
  $half = $s / 2.0
  # central spike
  $spike = @(
    (New-Object System.Drawing.PointF ([float]$cx),           ([float]($cy - $half))),
    (New-Object System.Drawing.PointF ([float]($cx + $s*0.075)), ([float]($cy - $half*0.62))),
    (New-Object System.Drawing.PointF ([float]($cx + $s*0.055)), ([float]($cy + $half*0.52))),
    (New-Object System.Drawing.PointF ([float]($cx - $s*0.055)), ([float]($cy + $half*0.52))),
    (New-Object System.Drawing.PointF ([float]($cx - $s*0.075)), ([float]($cy - $half*0.62)))
  )
  # side prongs, tapering outward
  $left = @(
    (New-Object System.Drawing.PointF ([float]($cx - $s*0.09)),  ([float]($cy - $half*0.30))),
    (New-Object System.Drawing.PointF ([float]($cx - $half*0.78)), ([float]($cy - $half*0.78))),
    (New-Object System.Drawing.PointF ([float]($cx - $half*0.92)), ([float]($cy - $half*0.50))),
    (New-Object System.Drawing.PointF ([float]($cx - $half*0.42)), ([float]($cy - $half*0.10))),
    (New-Object System.Drawing.PointF ([float]($cx - $s*0.13)),  ([float]($cy + $half*0.10)))
  )
  $right = @(
    (New-Object System.Drawing.PointF ([float]($cx + $s*0.09)),  ([float]($cy - $half*0.30))),
    (New-Object System.Drawing.PointF ([float]($cx + $half*0.78)), ([float]($cy - $half*0.78))),
    (New-Object System.Drawing.PointF ([float]($cx + $half*0.92)), ([float]($cy - $half*0.50))),
    (New-Object System.Drawing.PointF ([float]($cx + $half*0.42)), ([float]($cy - $half*0.10))),
    (New-Object System.Drawing.PointF ([float]($cx + $s*0.13)),  ([float]($cy + $half*0.10)))
  )
  # base bar
  $bar = @(
    (New-Object System.Drawing.PointF ([float]($cx - $half*0.46)), ([float]($cy + $half*0.52))),
    (New-Object System.Drawing.PointF ([float]($cx + $half*0.46)), ([float]($cy + $half*0.52))),
    (New-Object System.Drawing.PointF ([float]($cx + $half*0.46)), ([float]($cy + $half*0.74))),
    (New-Object System.Drawing.PointF ([float]($cx - $half*0.46)), ([float]($cy + $half*0.74)))
  )
  $dia = @(
    (New-Object System.Drawing.PointF ([float]$cx),              ([float]($cy - $half*0.10))),
    (New-Object System.Drawing.PointF ([float]($cx + $s*0.11)), ([float]($cy + $half*0.04))),
    (New-Object System.Drawing.PointF ([float]$cx),              ([float]($cy + $half*0.18))),
    (New-Object System.Drawing.PointF ([float]($cx - $s*0.11)), ([float]($cy + $half*0.04)))
  )
  foreach ($shape in @($spike, $left, $right, $bar)) {
    $g.FillPolygon($brush, [System.Drawing.PointF[]]$shape)
    if ($edge) { $g.DrawPolygon($edge, [System.Drawing.PointF[]]$shape) }
  }
  # the diamond is cut OUT (drawn in the field colour) to read as detail
  return $dia
}

function New-Pen($col, [double]$wd) {
  $p = New-Object System.Drawing.Pen $col, ([float]$wd)
  $p.LineJoin = [System.Drawing.Drawing2D.LineJoin]::Round
  return $p
}

# ---------------------------------------------------------------- MEDALLION 40x40
function Render-Medallion([string]$general, [string]$state) {
  $S = 40
  $bmp = New-Object System.Drawing.Bitmap $S, $S
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::FromArgb(0,0,0,0))
  $R = New-Object System.Drawing.Rectangle 0, 0, $S, $S

  # --- field colours by state
  switch ($state) {
    'slvr' { $fTop = $P.steelLt; $fBot = $P.steelDk; $rim = $P.steel;  $glyph = $P.goldDeep;   $glyphLt = $P.gold }
    'blue' { $fTop = $P.ukrBlueLt; $fBot = $P.ukrBlueDk; $rim = $P.gold; $glyph = $P.gold;    $glyphLt = $P.goldBright }
    'orng' { $fTop = $P.amber; $fBot = $P.amberDk; $rim = $P.goldBright; $glyph = $P.goldBright; $glyphLt = [System.Drawing.Color]::White }
    default { $fTop = $P.steelLt; $fBot = $P.steelDk; $rim = $P.steel; $glyph = $P.gold; $glyphLt = $P.goldBright }
  }

  # --- outer rim: bevelled ring
  $rimRect = New-Object System.Drawing.Rectangle 0, 0, ($S-1), ($S-1)
  $rimBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rimRect, $rim, $P.goldShade, 135
  $g.FillEllipse($rimBrush, 0, 0, ($S-1), ($S-1))
  $rimBrush.Dispose()

  # --- inner field with a vertical gradient + a soft top-left highlight
  $inRect = New-Object System.Drawing.Rectangle 4, 4, ($S-9), ($S-9)
  $field = New-Object System.Drawing.Drawing2D.LinearGradientBrush $inRect, $fTop, $fBot, 90
  $g.FillEllipse($field, 4, 4, ($S-9), ($S-9))
  $field.Dispose()

  # radial sheen so the field is not a flat fill
  $sheen = New-Object System.Drawing.Drawing2D.GraphicsPath
  $sheen.AddEllipse(5, 5, [int](($S-11)*0.62), [int](($S-11)*0.55))
  $sheenBrush = New-Object System.Drawing.Drawing2D.PathGradientBrush $sheen
  $sheenBrush.CenterColor = [System.Drawing.Color]::FromArgb(90, 255, 255, 255)
  $sheenBrush.SurroundColors = @([System.Drawing.Color]::FromArgb(0, 255, 255, 255))
  $g.FillPath($sheenBrush, $sheen)
  $sheenBrush.Dispose(); $sheen.Dispose()

  # --- the trident
  $gb = New-Object System.Drawing.Drawing2D.LinearGradientBrush (
      (New-Object System.Drawing.Rectangle 8, 8, 24, 24)), $glyphLt, $glyph, 120
  $edgePen = New-Pen ([System.Drawing.Color]::FromArgb(140, 0, 0, 0)) 0.7
  $dia = Draw-Tryzub $g 20.0 19.5 21.0 $gb $edgePen
  $gb.Dispose(); $edgePen.Dispose()

  # --- per-general motif, drawn small under the trident base
  $motifPen = New-Pen ([System.Drawing.Color]::FromArgb(210, $glyph.R, $glyph.G, $glyph.B)) 1.1
  switch ($general) {
    'zel'  { # laurel: two arcs sweeping up the sides
      $g.DrawArc($motifPen, 6, 6, ($S-13), ($S-13), 100, 70)
      $g.DrawArc($motifPen, 6, 6, ($S-13), ($S-13), 10, 70)
    }
    'hrom' { # crossed shovels: two short diagonals with heads
      $g.DrawLine($motifPen, 13.0, 30.0, 20.0, 34.0)
      $g.DrawLine($motifPen, 27.0, 30.0, 20.0, 34.0)
      $g.DrawRectangle($motifPen, 11.6, 28.6, 2.6, 2.6)
      $g.DrawRectangle($motifPen, 25.8, 28.6, 2.6, 2.6)
    }
    'melnyk' { # crossed rifles: two diagonals with a small sight
      $g.DrawLine($motifPen, 12.0, 35.0, 22.0, 29.0)
      $g.DrawLine($motifPen, 28.0, 35.0, 18.0, 29.0)
      $g.DrawLine($motifPen, 17.4, 30.6, 19.2, 29.4)
    }
    default { # plain: a single bar under the trident
      $g.DrawLine($motifPen, 14.0, 34.0, 26.0, 34.0)
    }
  }
  $motifPen.Dispose()

  # --- a dark inner rim, to seat the field in the ring
  $seat = New-Pen ([System.Drawing.Color]::FromArgb(120, 0, 0, 0)) 0.9
  $g.DrawEllipse($seat, 4, 4, ($S-9), ($S-9))
  $seat.Dispose()

  $g.Dispose()
  return $bmp
}

# ---------------------------------------------------------------- RANK 160x160
function Draw-Chevron($g, [double]$cx, [double]$y, [double]$w, [double]$thick, $brush, $pen) {
  $pts = @(
    (New-Object System.Drawing.PointF ([float]($cx - $w/2)), ([float]($y + $thick))),
    (New-Object System.Drawing.PointF ([float]$cx),              ([float]$y)),
    (New-Object System.Drawing.PointF ([float]($cx + $w/2)), ([float]($y + $thick))),
    (New-Object System.Drawing.PointF ([float]($cx + $w/2)), ([float]($y + $thick*2))),
    (New-Object System.Drawing.PointF ([float]$cx),              ([float]($y + $thick))),
    (New-Object System.Drawing.PointF ([float]($cx - $w/2)), ([float]($y + $thick*2)))
  )
  $g.FillPolygon($brush, [System.Drawing.PointF[]]$pts)
  if ($pen) { $g.DrawPolygon($pen, [System.Drawing.PointF[]]$pts) }
}
function Draw-Star($g, [double]$cx, [double]$cy, [double]$r, $brush, $pen) {
  $pts = @()
  for ($k = 0; $k -lt 10; $k++) {
    $ang = -[Math]::PI/2 + $k * [Math]::PI/5
    $rad = if ($k % 2 -eq 0) { $r } else { $r * 0.44 }
    $pts += New-Object System.Drawing.PointF ([float]($cx + [Math]::Cos($ang)*$rad)), ([float]($cy + [Math]::Sin($ang)*$rad))
  }
  $g.FillPolygon($brush, [System.Drawing.PointF[]]$pts)
  if ($pen) { $g.DrawPolygon($pen, [System.Drawing.PointF[]]$pts) }
}
function Draw-Wreath($g, [double]$cx, [double]$cy, [double]$r, $pen) {
  # A laurel wreath that actually reads at 160px: a thick open arc plus leaf ticks.
  # The caller's pen is thin (route lines); this draws its own heavier strokes.
  $wreathCol = $pen.Color
  $thick = New-Object System.Drawing.Pen $wreathCol, 4.5
  $thick.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $thick.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
  # two open arcs, gap at the top where the stars sit
  $g.DrawArc($thick, [float]($cx-$r), [float]($cy-$r*1.15), [float]($r*2), [float]($r*2.15), 118, 124)  # left
  $g.DrawArc($thick, [float]($cx-$r), [float]($cy-$r*1.15), [float]($r*2), [float]($r*2.15), 298, 124)  # right
  $thick.Dispose()
  # leaf ticks along both arcs
  $leaf = New-Object System.Drawing.Pen $wreathCol, 2.6
  $leaf.StartCap = [System.Drawing.Drawing2D.LineCap]::Round
  $leaf.EndCap   = [System.Drawing.Drawing2D.LineCap]::Round
  foreach ($side in @(0, 1)) {
    for ($k = 0; $k -lt 7; $k++) {
      $t = $k / 6.0
      $deg = if ($side -eq 0) { 124.0 + $t * 116.0 } else { 56.0 - $t * 116.0 }
      $ang = $deg * [Math]::PI / 180.0
      $ax = $cx + [Math]::Cos($ang) * $r
      $ay = $cy - [Math]::Sin($ang) * $r * 1.08
      $lx = [Math]::Cos($ang + 1.1) * 8.0
      $ly = -[Math]::Sin($ang + 1.1) * 8.0
      $g.DrawLine($leaf, [float]$ax, [float]$ay, [float]($ax + $lx), [float]($ay + $ly))
    }
  }
  $leaf.Dispose()
}

function Render-Rank([string]$name) {
  $S = 160
  $bmp = New-Object System.Drawing.Bitmap $S, $S
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $g.Clear([System.Drawing.Color]::FromArgb(0,0,0,0))

  # --- shield: navy field, gold border
  $shield = New-Object System.Drawing.Drawing2D.GraphicsPath
  $shield.AddPolygon([System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF 8, 6),
    (New-Object System.Drawing.PointF 152, 6),
    (New-Object System.Drawing.PointF 152, 96),
    (New-Object System.Drawing.PointF 80, 155),
    (New-Object System.Drawing.PointF 8, 96)
  ))
  $fieldRect = New-Object System.Drawing.Rectangle 8, 6, 144, 150
  $field = New-Object System.Drawing.Drawing2D.LinearGradientBrush $fieldRect, $P.navyLt, $P.navyDk, 90
  $g.FillPath($field, $shield)
  $field.Dispose()

  # top sheen
  $sheen = New-Object System.Drawing.Drawing2D.GraphicsPath
  $sheen.AddPolygon([System.Drawing.PointF[]]@(
    (New-Object System.Drawing.PointF 10, 8),
    (New-Object System.Drawing.PointF 150, 8),
    (New-Object System.Drawing.PointF 150, 52),
    (New-Object System.Drawing.PointF 10, 44)
  ))
  $sheenRect = New-Object System.Drawing.Rectangle 10, 8, 140, 44
  $sheenBrush = New-Object System.Drawing.Drawing2D.LinearGradientBrush $sheenRect, ([System.Drawing.Color]::FromArgb(80,255,255,255)), ([System.Drawing.Color]::FromArgb(0,255,255,255)), 90
  $g.FillPath($sheenBrush, $sheen)
  $sheenBrush.Dispose(); $sheen.Dispose()

  # border
  $border = New-Pen $P.gold 3.0
  $g.DrawPath($border, $shield)
  $border.Dispose()
  $inner = New-Pen ([System.Drawing.Color]::FromArgb(150,$P.goldDeep.R,$P.goldDeep.G,$P.goldDeep.B)) 1.0
  $g.DrawPath($inner, $shield)
  $inner.Dispose()
  $shield.Dispose()

  # --- gold gradient used by every glyph
  $goldRect = New-Object System.Drawing.Rectangle 20, 20, 120, 120
  $gold = New-Object System.Drawing.Drawing2D.LinearGradientBrush $goldRect, $P.goldBright, $P.goldDeep, 90
  $goldPen = New-Pen ([System.Drawing.Color]::FromArgb(180,60,40,0)) 1.2

  # --- rank glyphs, escalating
  $cx = 80.0
  switch -Regex ($name) {
    'Private' {
      Draw-Chevron $g $cx 62 74 15 $gold $goldPen
    }
    'Corporal' {
      Draw-Chevron $g $cx 46 74 13 $gold $goldPen
      Draw-Chevron $g $cx 76 74 13 $gold $goldPen
    }
    'Sergeant' {
      Draw-Chevron $g $cx 34 76 12 $gold $goldPen
      Draw-Chevron $g $cx 60 76 12 $gold $goldPen
      Draw-Chevron $g $cx 86 76 12 $gold $goldPen
    }
    'Lieutenant' {
      Draw-Chevron $g $cx 62 76 14 $gold $goldPen
      Draw-Star $g $cx 34 15 $gold $goldPen
    }
    'Captain' {
      Draw-Chevron $g $cx 72 76 13 $gold $goldPen
      Draw-Star $g ($cx-24) 38 13 $gold $goldPen
      Draw-Star $g ($cx+24) 38 13 $gold $goldPen
    }
    'Major' {
      Draw-Chevron $g $cx 78 78 12 $gold $goldPen
      Draw-Star $g ($cx-30) 40 12 $gold $goldPen
      Draw-Star $g $cx        30 12 $gold $goldPen
      Draw-Star $g ($cx+30) 40 12 $gold $goldPen
    }
    'Colonel' {
      Draw-Wreath $g $cx 82 46 $goldPen
      Draw-Chevron $g $cx 76 62 10 $gold $goldPen
      Draw-Star $g ($cx-20) 46 12 $gold $goldPen
      Draw-Star $g ($cx+20) 46 12 $gold $goldPen
    }
    'Brigadier' {
      Draw-Wreath $g $cx 82 48 $goldPen
      Draw-Star $g ($cx-30) 60 12 $gold $goldPen
      Draw-Star $g $cx        42 13 $gold $goldPen
      Draw-Star $g ($cx+30) 60 12 $gold $goldPen
    }
    'Commander' {
      Draw-Wreath $g $cx 84 50 $goldPen
      Draw-Star $g $cx        44 17 $gold $goldPen
      Draw-Star $g ($cx-34) 68 11 $gold $goldPen
      Draw-Star $g ($cx+34) 68 11 $gold $goldPen
      Draw-Star $g ($cx-17) 92 10 $gold $goldPen
      Draw-Star $g ($cx+17) 92 10 $gold $goldPen
    }
    'General' {
      Draw-Wreath $g $cx 84 54 $goldPen
      # crossed batons
      $bat = New-Pen ([System.Drawing.Color]::FromArgb(230,$P.gold.R,$P.gold.G,$P.gold.B)) 4.0
      $g.DrawLine($bat, 40.0, 108.0, 120.0, 44.0)
      $g.DrawLine($bat, 40.0, 44.0, 120.0, 108.0)
      $bat.Dispose()
      Draw-Star $g $cx 52 19 $gold $goldPen
      Draw-Star $g ($cx-36) 78 11 $gold $goldPen
      Draw-Star $g ($cx+36) 78 11 $gold $goldPen
      Draw-Star $g ($cx-18) 100 10 $gold $goldPen
      Draw-Star $g ($cx+18) 100 10 $gold $goldPen
    }
    default {
      Draw-Chevron $g $cx 62 74 15 $gold $goldPen
    }
  }
  $gold.Dispose(); $goldPen.Dispose()
  $g.Dispose()
  return $bmp
}

# ---------------------------------------------------------------- write medallions
'=== MEDALLIONS (12 files, 40x40) ==='
$genPrefix = @{ 'zel'='UkrZelGeneral'; 'hrom'='UkrHromGeneral'; 'melnyk'='UkrMelnykGeneral'; 'base'='UkrGeneral' }
$states = @('slvr','blue','orng')
$made = 0
foreach ($gk in $genPrefix.Keys) {
  foreach ($st in $states) {
    $file = 'ukr_ui_' + $genPrefix[$gk] + '_' + $st + '.tga'
    $path = Join-Path $texDir $file
    if (-not (Test-Path $path)) { '   MISSING ' + $file; continue }
    Copy-Item $path (Join-Path $bkDir $file) -Force
    $img = Render-Medallion $gk $st
    $sheet = Read-Sheet $path
    for ($y=0; $y -lt $img.Height; $y++) { for ($x=0; $x -lt $img.Width; $x++) { $sheet.Bmp.SetPixel($x,$y,$img.GetPixel($x,$y)) } }
    Write-Sheet $sheet $path
    $sheet.Bmp.Dispose(); $img.Dispose()
    $made++
  }
}
"   wrote $made medallions"

# ---------------------------------------------------------------- write ranks
'=== RANKS (10 cells on ukr_rank_badges.tga) ==='
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$rankSheetPath = Join-Path $texDir 'ukr_rank_badges.tga'
Copy-Item $rankSheetPath (Join-Path $bkDir 'ukr_rank_badges.tga') -Force
$rsheet = Read-Sheet $rankSheetPath
$n = 0
foreach ($im in ($imgs | Where-Object { $_.Tex -eq 'ukr_rank_badges.tga' -and $_.Name -match '^Rank_' })) {
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  $img = Render-Rank $im.Name
  for ($y=0; $y -lt $ch; $y++) {
    for ($x=0; $x -lt $cw; $x++) {
      $c = $img.GetPixel([Math]::Min($x,$img.Width-1), [Math]::Min($y,$img.Height-1))
      $rsheet.Bmp.SetPixel($im.L+$x, $im.T+$y, $c)
    }
  }
  $img.Dispose()
  $n++
}
"   wrote $n rank cells"
Write-Sheet $rsheet $rankSheetPath
$rsheet.Bmp.Dispose()

'DONE'
