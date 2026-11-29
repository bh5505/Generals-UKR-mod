# A19-Tray.ps1 - author the powers shortcut-bar tray images (last GLA chrome in the mod).
#   ukr_cb_tray.tga      128x256, art (1,1)-(61,215)  = 60x214 root tray column
#   ukr_cb_traysmall.tga 128x64,  art (1,1)-(61,57)   = 60x56  power-button cell
# Appends MappedImage blocks UkrCB_Tray / UkrCB_TraySmall inside TRAY-START/END markers.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\UiArt.ps1')
. (Join-Path $proj 'tools\DdsOps.ps1')

$cbBlue   = UHex '#0057B7'
$cbBlueDk = UHex '#003E80'
$cbYellow = UHex '#FFD700'
$cbHi     = UHex '#39404C'
$cbInk    = UHex '#0C0E11'

function CBFill2($img, [int]$x0, [int]$y0, [int]$wd, [int]$ht) {
  for ($yy = $y0; $yy -lt $y0 + $ht; $yy++) {
    $t = [Math]::Min(1.0, [Math]::Max(0.0, [double]($yy - $y0) / [Math]::Max(1, $ht - 1)))
    $col = if ($t -lt 0.35) { UMix (UHex '#262B33') (UHex '#1D2127') ($t / 0.35) } else { UMix (UHex '#1D2127') (UHex '#14171C') (($t - 0.35) / 0.65) }
    URect $img $x0 $yy $wd 1 $col
  }
}

# ---------------------------------------------------------------- tray column 60x214
$tray = UImg 128 256 0
CBFill2 $tray 1 1 60 214
# top cap: blue band + yellow hairline (visible in the 34px cap zone after the 418px stretch)
URect $tray 1 1 60 1 $cbHi
URect $tray 1 2 60 5 $cbBlue
URect $tray 1 7 60 2 $cbYellow
# subtle darker seams where the button gaps land after the 214->418 stretch
foreach ($sy in @(31, 49, 67, 85, 103, 121, 139, 156, 174, 191)) {
  URect $tray 1 $sy 60 2 $cbInk
  URect $tray 1 ($sy + 2) 60 1 $cbHi
}
# right edge shadow (the tray hugs the screen edge)
URect $tray 58 1 2 214 $cbInk
URect $tray 58 9 1 206 $cbHi
# faint tryzub watermark in the cap zone (stretched to ~30x40 on screen)
UTrident $tray 30 18 26 (UArgb 42 0 87 183) 'C'
# bottom end plate
URect $tray 1 213 60 2 $cbInk
WriteTga32 (Join-Path $proj 'mod\uk\Art\Textures\ukr_cb_tray.tga') 128 256 $tray.Px | Out-Null
Write-Host 'ukr_cb_tray.tga written (128x256, art 60x214 at 1,1)'

# ---------------------------------------------------------------- cell 60x56
$cell = UImg 128 64 0
CBFill2 $cell 1 1 60 56
URect $cell 1 1 60 1 $cbBlue
URect $cell 1 55 60 1 $cbBlueDk
URect $cell 1 1 1 56 $cbBlue
URect $cell 60 1 1 56 $cbBlueDk
URect $cell 2 2 58 1 $cbHi
# corner rivets so the cell frame reads even under the cameo
foreach ($pt in @(@(4,4), @(56,4), @(4,52), @(56,52))) {
  UDisc $cell $pt[0] $pt[1] 1.2 (UArgb 130 255 215 0)
}
WriteTga32 (Join-Path $proj 'mod\uk\Art\Textures\ukr_cb_traysmall.tga') 128 64 $cell.Px | Out-Null
Write-Host 'ukr_cb_traysmall.tga written (128x64, art 60x56 at 1,1)'

# ---------------------------------------------------------------- MappedImage blocks
function TrayBlock($name, $tex, [int]$tw, [int]$th, [int]$l, [int]$t, [int]$r, [int]$b) {
  return ("MappedImage $name`r`n  Texture = $tex`r`n  TextureWidth = $tw`r`n  TextureHeight = $th`r`n  Coords = Left:$l Top:$t Right:$r Bottom:$b`r`n  Status = NONE`r`nEnd`r`n")
}
$blk = New-Object System.Text.StringBuilder
[void]$blk.Append("; ===== TRAY-START (powers shortcut-bar tray, authored by A19 chrome pass) =====`r`n`r`n")
[void]$blk.Append((TrayBlock 'UkrCB_Tray' 'ukr_cb_tray.tga' 128 256 1 1 61 215))
[void]$blk.Append((TrayBlock 'UkrCB_TraySmall' 'ukr_cb_traysmall.tga' 128 64 1 1 61 57))
[void]$blk.Append("; ===== TRAY-END =====`r`n")
[System.IO.File]::AppendAllText((Join-Path $proj 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'), $blk.ToString(), [System.Text.Encoding]::ASCII)
Write-Host 'MappedImage blocks appended (TRAY-START/END)'

# ---------------------------------------------------------------- scheme fragment lines
$fragPath = Join-Path $proj 'mod\work\ui\CHROME-FRAGMENT.txt'
$note = @(
  '',
  '# ---- shortcut-bar tray pass (added later) ----',
  '# The PlayerTemplate field SpecialPowerShortcutWinName = GenPowersShortcutBarGLA.wnd is',
  '# repointed by the orchestrator (the WND clone references these two names):',
  'OLD: (GenPowersShortcutBarGLA.wnd ENABLEDDRAWDATA) IMAGE: SATray',
  'NEW: (GenPowersShortcutBarGLA.wnd ENABLEDDRAWDATA) IMAGE: UkrCB_Tray',
  'OLD: (GenPowersShortcutBarGLA.wnd 11x ButtonParent ENABLEDDRAWDATA) IMAGE: SUTraySmall',
  'NEW: (GenPowersShortcutBarGLA.wnd 11x ButtonParent ENABLEDDRAWDATA) IMAGE: UkrCB_TraySmall',
  '# Note: these live in the WND, not in an INI - the clone of the WND carries the swap.'
) -join "`r`n"
[System.IO.File]::AppendAllText($fragPath, $note + "`r`n", [System.Text.Encoding]::ASCII)
Write-Host 'fragment note appended -> CHROME-FRAGMENT.txt'
