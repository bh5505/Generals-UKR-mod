# B05-RankFixup2.ps1 - one-off: redraw General/Brigadier/Commander with a SOLID (grade C)
# tryzub at h=66 - the grade-A outline read too wiry next to the chevrons in the visual audit.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\UiArt.ps1')
. (Join-Path $proj 'tools\DdsOps.ps1')

$cbBlue     = UHex '#0057B7'
$cbYellow   = UHex '#FFD700'
$cbYellowDk = UHex '#B8960A'
$cbHi       = UHex '#39404C'
$cbInk      = UHex '#0C0E11'

function RkPlate($img, [int]$bx, [int]$by) {
  for ($yy = $by; $yy -lt $by + 160; $yy++) {
    $t = [Math]::Min(1.0, [Math]::Max(0.0, [double]($yy - $by) / 159.0))
    $col = if ($t -lt 0.35) { UMix (UHex '#262B33') (UHex '#1D2127') ($t / 0.35) } else { UMix (UHex '#1D2127') (UHex '#14171C') (($t - 0.35) / 0.65) }
    URect $img $bx $yy 160 1 $col
  }
  URect $img $bx $by 160 2 $cbBlue
  URect $img $bx ($by + 158) 160 2 $cbBlue
  URect $img $bx $by 2 160 $cbBlue
  URect $img ($bx + 158) $by 2 160 $cbBlue
  URect $img ($bx + 2) ($by + 2) 156 1 $cbHi
  URect $img ($bx + 2) ($by + 156) 156 1 $cbInk
  URect $img ($bx + 2) ($by + 3) 156 2 $cbYellowDk
}

function RkBar($img, [int]$cx, [int]$y) {
  URect $img ($cx - 28) ($y + 1) 56 7 (UArgb 150 (UR $cbYellowDk) (UG $cbYellowDk) (UB $cbYellowDk))
  URect $img ($cx - 28) $y 56 7 $cbYellow
}

$tgaPath = Join-Path $proj 'mod\uk\Art\Textures\ukr_rank_badges.tga'
$img = ReadTga $tgaPath
$cells = @(@('General', 410, 212, 0), @('Brigadier', 614, 212, 1), @('Commander', 818, 212, 2))
foreach ($c in $cells) {
  $bx = $c[1]; $by = $c[2]; $bars = $c[3]; $cx = $bx + 80
  URect $img $bx $by 160 160 0          # clear the cell
  RkPlate $img $bx $by
  UTrident $img $cx ($by + 82) 66 $cbYellow 'C'
  for ($k = 0; $k -lt $bars; $k++) { RkBar $img $cx ($by + 126 + $k * 16) }
  Write-Output ("redrew {0} (bars {1})" -f $c[0], $bars)
}
WriteTga32 $tgaPath 1024 512 $img.Px | Out-Null
Write-Output 'tga rewritten'

$chk = ReadTga $tgaPath
foreach ($c in $cells) {
  $bx = $c[1]; $by = $c[2]; $yellow = 0; $npx = 0
  for ($y = $by; $y -lt $by + 160; $y++) {
    for ($x = $bx; $x -lt $bx + 160; $x++) {
      $cc = $chk.Px[$y * $chk.W + $x]; $npx++
      $a = ($cc -shr 24) -band 0xFF
      $r = ($cc -shr 16) -band 0xFF; $g = ($cc -shr 8) -band 0xFF; $b = $cc -band 0xFF
      if ($a -gt 200 -and $r -gt 200 -and $g -gt 170 -and $b -lt 120) { $yellow++ }
    }
  }
  Write-Output ("{0,-10} yellow {1}" -f $c[0], $yellow)
}
& (Join-Path $proj 'tools\A19-TgaPreview.ps1') -Tga 'mod\uk\Art\Textures\ukr_rank_badges.tga' -Out (Join-Path $proj 'mod\work\ui\preview\rank_badges.png') -Scale 1.0 | Out-Null
Write-Output 'preview refreshed'
