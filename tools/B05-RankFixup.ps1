# B05-RankFixup.ps1 - one-off: add the missing rank bars to the General-tier badges
# (B05-RankBadges.ps1 v1 used bars = n-9 instead of n-8: Brigadier has no bar, Commander one).
# Brigadier cell (614,212): needs the bar at rel y=126  -> atlas y 338
# Commander cell (818,212): has the rel-126 bar, needs the rel-142 bar -> atlas y 354
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\UiArt.ps1')
. (Join-Path $proj 'tools\DdsOps.ps1')

$cbYellow   = UHex '#FFD700'
$cbYellowDk = UHex '#B8960A'

$tgaPath = Join-Path $proj 'mod\uk\Art\Textures\ukr_rank_badges.tga'
$img = ReadTga $tgaPath
Write-Output ("loaded {0}x{1}" -f $img.W, $img.H)

function RkBar($img, [int]$cx, [int]$y) {
  URect $img ($cx - 28) ($y + 1) 56 7 (UArgb 150 (UR $cbYellowDk) (UG $cbYellowDk) (UB $cbYellowDk))
  URect $img ($cx - 28) $y 56 7 $cbYellow
}

# Brigadier: cx = 614+80 = 694
RkBar $img 694 338
# Commander: cx = 818+80 = 898
RkBar $img 898 354

WriteTga32 $tgaPath 1024 512 $img.Px | Out-Null
Write-Output 'tga rewritten'

# re-verify the three general-tier cells
$chk = ReadTga $tgaPath
$cells = @(@('General', 410, 212, 512), @('Brigadier', 614, 212, 904), @('Commander', 818, 212, 1296))
foreach ($c in $cells) {
  $bx = $c[1]; $by = $c[2]; $yellow = 0
  for ($y = $by; $y -lt $by + 160; $y++) {
    for ($x = $bx; $x -lt $bx + 160; $x++) {
      $cc = $chk.Px[$y * $chk.W + $x]
      $a = ($cc -shr 24) -band 0xFF
      $r = ($cc -shr 16) -band 0xFF; $g = ($cc -shr 8) -band 0xFF; $b = $cc -band 0xFF
      if ($a -gt 200 -and $r -gt 200 -and $g -gt 170 -and $b -lt 120) { $yellow++ }
    }
  }
  Write-Output ("{0,-10} yellow {1} (expected ~{2})" -f $c[0], $yellow, $c[3])
}

# refresh the bounded visual audit
& (Join-Path $proj 'tools\A19-TgaPreview.ps1') -Tga 'mod\uk\Art\Textures\ukr_rank_badges.tga' -Out (Join-Path $proj 'mod\work\ui\preview\rank_badges.png') -Scale 1.0 | Out-Null
Write-Output 'preview refreshed'
