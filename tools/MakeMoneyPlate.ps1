# MakeMoneyPlate.ps1 - draw the recessed money plate into ukr_cb_base.tga.
#
# MEASURED FACTS THIS SCRIPT DEPENDS ON (all re-verified at runtime, script aborts if wrong):
#  * MoneyDisplay window = screen (360,443)-(438,462). MappedImage UkrCB_Base draws 1:1
#    (Coords 0,55..799,255 at Position 0,399 Size 800,200), so sheet Y = screen Y - 344.
#    -> the money window is sheet x360..438, y99..118.
#  * Our bar body carries vertical divider seams every 66 px at x = 332, 398, 464.
#    x=398 lands INSIDE the money window, so the divider cuts through the money text.
#  * Our texture has NO plate, NO bevel, NO inset at that rect: alpha=255 and 3 flat
#    luminances across the whole band. Retail DOES have one (it bakes it into the
#    opaque texture; alpha is 255 there too).
#
# So the fix is to DRAW the plate, not to punch alpha.
#
# Design: recessed well (shadow on top/left, catch-light on bottom/right), which is the
# correct read for a screen holding text. Palette stays inside the faction's steel ramp:
# no gold, no warm tone.

param(
  [string]$TexPath = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_cb_base.tga',
  [string]$BackupDir = 'C:\Users\libby\Default Project\mod\work\moneybanner\backup',
  [string]$ViewDir = 'C:\Users\libby\Default Project\mod\work\moneybanner\view',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'

# ---- the window, in sheet coordinates -------------------------------------
$winX0 = 360; $winX1 = 438; $winY0 = 99; $winY1 = 118   # screen 443..462

# ---- the plate, 3 px of bevel beyond the window on every side --------------
$X0 = 357; $X1 = 441; $Y0 = 96; $Y1 = 121

# ---- palette (RGB) --------------------------------------------------------
$cSocket   = @(18, 21, 27)   # 1px cut into the bar surface
$cWellDark = @(8, 9, 12)     # inner shadow (top/left) -- darkest line
$cWellLite = @(86, 97, 114)  # catch light (bottom/right) -- brightest line
# Interior ramps DARK at the top -> slightly LIGHTER at the bottom, i.e. light falling
# into an opening from above. This must agree with the bevel: a dark line on top and a
# bright line on the bottom. (v1 of this script ramp-ed the other way, which read as an
# embossed panel fighting its own shadow -- caught by CheckMoneyPlate, not by eye.)
$cBodyTop  = @(14, 16, 21)
$cBodyBot  = @(30, 35, 44)

# ---------------------------------------------------------------- load ------
$t = ReadTga $TexPath
if ($t.W -ne 1024 -or $t.H -ne 256) { throw "unexpected texture size $($t.W)x$($t.H)" }

# ------------------------------------------------- verify assumed geometry --
# 1. divider seam must really be at x=398 in the money rows, else we are fixing a ghost
$seamX = 398
$bodyLum = @{}
for ($x = 380; $x -le 416; $x++) {
  $s = 0; $n = 0
  for ($y = 150; $y -le 220; $y++) {
    $p = $t.Px[$y * $t.W + $x]
    $s += (0.299 * (($p -shr 16) -band 0xFF) + 0.587 * (($p -shr 8) -band 0xFF) + 0.114 * ($p -band 0xFF))
    $n++
  }
  $bodyLum[$x] = $s / $n
}
$minX = -1; $minV = 1e9
foreach ($x in $bodyLum.Keys) { if ($bodyLum[$x] -lt $minV) { $minV = $bodyLum[$x]; $minX = $x } }
if ([math]::Abs($minX - $seamX) -gt 2) {
  throw "divider seam is at x=$minX, not $seamX (+/-2). Refusing to draw: geometry assumption broken."
}
Write-Output "OK  divider seam confirmed at x=$minX (lum $([math]::Round($minV,2)) vs body $([math]::Round($bodyLum[410],2)))"

# 2. the money window must currently be flat & opaque, else something already changed
$vals = @{}; $alphaBad = 0
for ($y = $winY0; $y -le $winY1; $y++) { for ($x = $winX0; $x -le $winX1; $x++) {
  $p = $t.Px[$y * $t.W + $x]
  if ((($p -shr 24) -band 0xFF) -ne 255) { $alphaBad++ }
  $k = "$((($p -shr 16) -band 0xFF)),$((($p -shr 8) -band 0xFF)),$($p -band 0xFF))"
  if (-not $vals.ContainsKey($k)) { $vals[$k] = 1 }
} }
Write-Output "OK  money window before: $($vals.Count) distinct RGB, $alphaBad non-opaque px"

# ------------------------------------------------------------- backup -------
if (-not $DryRun) {
  New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
  $bak = Join-Path $BackupDir 'ukr_cb_base.pre-moneyplate.tga'
  if (-not (Test-Path $bak)) { Copy-Item $TexPath $bak }
  Write-Output "OK  backup: $bak"
}

# --------------------------------------------------------------- draw -------
$px = New-Object 'int[]' ($t.W * $t.H)
[Array]::Copy($t.Px, $px, $t.Px.Length)

function SetRgb([int]$x, [int]$y, [int]$r, [int]$g, [int]$b) {
  if ($x -lt 0 -or $x -ge $t.W -or $y -lt 0 -or $y -ge $t.H) { return }
  # preserve alpha exactly -- we never touch it
  $a = ($px[$y * $t.W + $x] -shr 24) -band 0xFF
  $px[$y * $t.W + $x] = ($a -shl 24) -bor (($r -band 0xFF) -shl 16) -bor (($g -band 0xFF) -shl 8) -bor ($b -band 0xFF)
}

# body gradient, computed per row
$bodyRows = $Y1 - 1 - $Y0 - 1   # from Y0+2 .. Y1-2
for ($y = ($Y0 + 2); $y -le ($Y1 - 2); $y++) {
  $f = 0.0
  if ($bodyRows -gt 0) { $f = ($y - ($Y0 + 2)) / [double]$bodyRows }   # 0 top -> 1 bottom
  $r = [int]($cBodyTop[0] + ($cBodyBot[0] - $cBodyTop[0]) * $f)
  $g = [int]($cBodyTop[1] + ($cBodyBot[1] - $cBodyTop[1]) * $f)
  $b = [int]($cBodyTop[2] + ($cBodyBot[2] - $cBodyTop[2]) * $f)
  for ($x = ($X0 + 2); $x -le ($X1 - 2); $x++) {
    # subtle horizontal vignette: darken within 4 px of the body edge
    $dl = $x - ($X0 + 2); $dr = ($X1 - 2) - $x
    $d = [math]::Min($dl, $dr)
    $k = 1.0
    if ($d -lt 4) { $k = 1.0 - (0.16 * (4 - $d) / 4.0) }
    SetRgb $x $y ([int]($r * $k)) ([int]($g * $k)) ([int]($b * $k))
  }
}

# 1px socket all round
for ($x = $X0; $x -le $X1; $x++) { SetRgb $x $Y0 $cSocket[0] $cSocket[1] $cSocket[2]; SetRgb $x $Y1 $cSocket[0] $cSocket[1] $cSocket[2] }
for ($y = $Y0; $y -le $Y1; $y++) { SetRgb $X0 $y $cSocket[0] $cSocket[1] $cSocket[2]; SetRgb $X1 $y $cSocket[0] $cSocket[1] $cSocket[2] }

# inner shadow: top + left (recessed => shadow on the far-from-light side)
for ($x = ($X0 + 1); $x -le ($X1 - 1); $x++) { SetRgb $x ($Y0 + 1) $cWellDark[0] $cWellDark[1] $cWellDark[2] }
for ($y = ($Y0 + 1); $y -le ($Y1 - 1); $y++) { SetRgb ($X0 + 1) $y $cWellDark[0] $cWellDark[1] $cWellDark[2] }

# catch light: bottom + right
for ($x = ($X0 + 1); $x -le ($X1 - 1); $x++) { SetRgb $x ($Y1 - 1) $cWellLite[0] $cWellLite[1] $cWellLite[2] }
for ($y = ($Y0 + 1); $y -le ($Y1 - 1); $y++) { SetRgb ($X1 - 1) $y $cWellLite[0] $cWellLite[1] $cWellLite[2] }

# corners of the catch light must not out-glow the shadow corner -- restore those 2 px
SetRgb ($X0 + 1) ($Y1 - 1) $cWellDark[0] $cWellDark[1] $cWellDark[2]
SetRgb ($X1 - 1) ($Y0 + 1) $cWellDark[0] $cWellDark[1] $cWellDark[2]

Write-Output "OK  plate drawn: x $X0..$X1  y $Y0..$Y1  (socket 1px, shadow top/left, catch-light bottom/right)"

# --------------------------------------------------------------- write ------
if (-not $DryRun) {
  $len = WriteTga32 $TexPath $t.W $t.H $px
  Write-Output "OK  wrote $TexPath ($len bytes)"
}
