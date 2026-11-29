# B05-RankBadges.ps1 - author the Ukrainian rank badges (B-05 onboarding, Gap-Report-004 Gap 5).
#
# The engine's ONLY rank-badge lookups are data-driven from the PlayerTemplate BaseSide field:
#   PopupPlayerInfo.cpp:127  fullImageName.format("Rank_%s%s", rankNames[rank], side.str());
#   PopupPlayerInfo.cpp:1063 lookupRankImage(pPlayerTemplate->getBaseSide(), currentRank);
# rankNames[] = Private..Commander (TEN entries), so TEN images are needed per side, not five.
# Ukraine's four templates already carry BaseSide = Ukraine, so the engine looks up
# Rank_PrivateUkraine .. Rank_CommanderUkraine - which resolve to nothing today. Authoring them
# needs ZERO wiring.
#
# Retail reference: SCShellUserInterface512.INI Rank_* = 160x160 rects on a 512 page; the popup
# window "WinRank" (PopupPlayerInfo.wnd) is 160x160 at 800x600, so native art == drawn size.
#
# Output:
#   mod\uk\Art\Textures\ukr_rank_badges.tga      1024x512 atlas, ten 160x160 badges
#   mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI  RANK-START/END section
#   mod\work\ui\preview\rank_badges.png          bounded visual audit
#
# PS 5.1 traps honoured: single-line param(), no bare + inside @(), case-unique variable names.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\UiArt.ps1')
. (Join-Path $proj 'tools\DdsOps.ps1')

$cbBlue     = UHex '#0057B7'
$cbYellow   = UHex '#FFD700'
$cbYellowDk = UHex '#B8960A'
$cbHi       = UHex '#39404C'
$cbInk      = UHex '#0C0E11'

# ---------------------------------------------------------------- atlas 1024x512, 10 rects 160x160
$BW = 160
$cols = @(2, 206, 410, 614, 818)
$rows = @(2, 212)
$names = @('Private','Corporal','Sergeant','Lieutenant','Captain','Major','Colonel','General','Brigadier','Commander')

function RkPlate($img, [int]$bx, [int]$by) {
  # steel gradient over the full 160x160 cell
  for ($yy = $by; $yy -lt $by + 160; $yy++) {
    $t = [Math]::Min(1.0, [Math]::Max(0.0, [double]($yy - $by) / 159.0))
    $col = if ($t -lt 0.35) { UMix (UHex '#262B33') (UHex '#1D2127') ($t / 0.35) } else { UMix (UHex '#1D2127') (UHex '#14171C') (($t - 0.35) / 0.65) }
    URect $img $bx $yy 160 1 $col
  }
  # 2px blue frame, top bevel highlight, bottom ink
  URect $img $bx $by 160 2 $cbBlue
  URect $img $bx ($by + 158) 160 2 $cbBlue
  URect $img $bx $by 2 160 $cbBlue
  URect $img ($bx + 158) $by 2 160 $cbBlue
  URect $img ($bx + 2) ($by + 2) 156 1 $cbHi
  URect $img ($bx + 2) ($by + 156) 156 1 $cbInk
  # yellow hairline inside the top edge (chrome-pass signature)
  URect $img ($bx + 2) ($by + 3) 156 2 $cbYellowDk
}

function RkChevron($img, [double]$cx, [double]$apexY, [double]$hw, [int]$col) {
  # one rank chevron: apex up, arms down; dark offset shadow for read on steel
  $drop = 16.0
  ULine $img ($cx - $hw) ($apexY + $drop + 2) $cx ($apexY + 2) 7.0 (UArgb 150 (UR $cbYellowDk) (UG $cbYellowDk) (UB $cbYellowDk))
  ULine $img $cx ($apexY + 2) ($cx + $hw) ($apexY + $drop + 2) 7.0 (UArgb 150 (UR $cbYellowDk) (UG $cbYellowDk) (UB $cbYellowDk))
  ULine $img ($cx - $hw) ($apexY + $drop) $cx $apexY 6.0 $col
  ULine $img $cx $apexY ($cx + $hw) ($apexY + $drop) 6.0 $col
}

function RkBar($img, [int]$cx, [int]$y) {
  URect $img ($cx - 28) ($y + 1) 56 7 (UArgb 150 (UR $cbYellowDk) (UG $cbYellowDk) (UB $cbYellowDk))
  URect $img ($cx - 28) $y 56 7 $cbYellow
}

$atlas = UImg 1024 512 0
$defs = New-Object System.Collections.ArrayList

for ($i = 0; $i -lt 10; $i++) {
  $bx = $cols[$i % 5]
  $by = $rows[[int][Math]::Floor($i / 5)]
  $cx = $bx + 80
  RkPlate $atlas $bx $by
  $n = $i + 1
  if ($n -le 7) {
    # enlisted + field-officer ladder: chevrons, officers add bars
    if ($n -le 4) {
      # chevrons only, stack centred on cy = badge-relative y 88
      $span = ($n - 1) * 14 + 16
      $y0 = [int](88 - $span / 2.0)
      for ($k = 0; $k -lt $n; $k++) { RkChevron $atlas $cx ($by + $y0 + $k * 14) 50 $cbYellow }
      [void]$defs.Add(@($i, $bx, $by, 'chev', $n, 0))
    } else {
      # 4 chevrons from rel y=52, then (n-4) bars
      for ($k = 0; $k -lt 4; $k++) { RkChevron $atlas $cx ($by + 52 + $k * 14) 50 $cbYellow }
      for ($k = 0; $k -lt ($n - 4); $k++) { RkBar $atlas $cx ($by + 120 + $k * 14) }
      [void]$defs.Add(@($i, $bx, $by, 'chev', 4, ($n - 4)))
    }
  } else {
    # general tier: solid yellow tryzub (no faint watermark - the insignia is the tryzub)
    $th = 60
    $bars = $n - 8   # General 0, Brigadier 1, Commander 2
    $ty = $by + 88 - 10 - $bars * 4
    UTrident $atlas $cx $ty $th $cbYellow 'A'
    for ($k = 0; $k -lt $bars; $k++) { RkBar $atlas $cx ($by + 126 + $k * 16) }
    [void]$defs.Add(@($i, $bx, $by, 'trz', 0, $bars))
  }
  Write-Host ("badge {0,-10} rect ({1},{2})-({3},{4})" -f $names[$i], $bx, $by, ($bx + 160), ($by + 160))
}

WriteTga32 (Join-Path $proj 'mod\uk\Art\Textures\ukr_rank_badges.tga') 1024 512 $atlas.Px | Out-Null
Write-Host 'ukr_rank_badges.tga written (1024x512, ten 160x160 badges)'

# ---------------------------------------------------------------- numeric self-verification
$chk = ReadTga (Join-Path $proj 'mod\uk\Art\Textures\ukr_rank_badges.tga')
$fail = 0
for ($i = 0; $i -lt 10; $i++) {
  $bx = $cols[$i % 5]; $by = $rows[[int][Math]::Floor($i / 5)]
  $opaque = 0; $yellow = 0; $blue = 0; $lumSum = 0.0; $npx = 0
  for ($y = $by; $y -lt $by + 160; $y++) {
    for ($x = $bx; $x -lt $bx + 160; $x++) {
      $c = $chk.Px[$y * $chk.W + $x]; $npx++
      $a = ($c -shr 24) -band 0xFF
      if ($a -gt 32) { $opaque++ }
      $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
      if ($a -gt 200 -and $r -gt 200 -and $g -gt 170 -and $b -lt 120) { $yellow++ }
      if ($a -gt 200 -and $b -gt 110 -and $r -lt 90 -and $g -lt 130) { $blue++ }
      $lumSum += (0.299 * $r + 0.587 * $g + 0.114 * $b)
    }
  }
  $d = $defs[$i]
  $ok = ($opaque -eq $npx) -and ($blue -ge 1200) -and ($yellow -gt 300)
  if (-not $ok) { $fail++ }
  Write-Output ("{0,-10} opaque {1,3}% blue {2,5} yellow {3,5} lum {4,5:0}  kind {5} n {6} bars {7}  {8}" -f $names[$i], [int](100 * $opaque / $npx), $blue, $yellow, ($lumSum / $npx), $d[3], $d[4], $d[5], $(if ($ok) { 'OK' } else { 'FAIL' }))
}
if ($fail -gt 0) { throw "$fail badge(s) failed numeric verification" }

# ---------------------------------------------------------------- MappedImage blocks
function RankBlock($name, [int]$l, [int]$t) {
  $r = $l + 160; $b = $t + 160
  return ("MappedImage $name`r`n  Texture = ukr_rank_badges.tga`r`n  TextureWidth = 1024`r`n  TextureHeight = 512`r`n  Coords = Left:$l Top:$t Right:$r Bottom:$b`r`n  Status = NONE`r`nEnd`r`n")
}
$blk = New-Object System.Text.StringBuilder
[void]$blk.Append("; ===== RANK-START (Ukrainian rank badges for the player-info popup lookup Rank_<Name><BaseSide>, authored by B-05 onboarding) =====`r`n`r`n")
for ($i = 0; $i -lt 10; $i++) {
  $bx = $cols[$i % 5]; $by = $rows[[int][Math]::Floor($i / 5)]
  [void]$blk.Append((RankBlock ("Rank_" + $names[$i] + "Ukraine") $bx $by))
}
[void]$blk.Append("; ===== RANK-END =====`r`n")
[System.IO.File]::AppendAllText((Join-Path $proj 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'), $blk.ToString(), [System.Text.Encoding]::ASCII)
Write-Host 'MappedImage blocks appended (RANK-START/END)'

# ---------------------------------------------------------------- bounded visual audit
& (Join-Path $proj 'tools\A19-TgaPreview.ps1') -Tga 'mod\uk\Art\Textures\ukr_rank_badges.tga' -Out (Join-Path $proj 'mod\work\ui\preview\rank_badges.png') -Scale 1.0 | Out-Null
Write-Host 'preview -> mod\work\ui\preview\rank_badges.png'
