# MakeAirDroneTextures.ps1 - UKR air/drone war-detail textures (agent Y1/E1/J1/Z1/C4).
#
# Derives every output from an already-shipped ukr_* livery texture, so UV layout and the
# alpha silhouette are inherited unchanged; only material + war-specific read is repainted.
# All output names live in this agent's namespace (ukr_y1*/ukr_e1*/ukr_j1*/ukr_z1*/ukr_c4*),
# so nothing shipped is overwritten (BUILD-ORDER "disjoint names only").
#
# Palette per mod\work\WAR-ART-DIRECTION.md:
#   blue #0057B7, yellow #FFD700, olive-drab hull, cope-cage steel (lighter than hull),
#   drone carbon near-black graphite, decoy plywood pale flat tan.
#
# PS 5.1 trap: this build mis-evaluates bare `+`/`-` inside call argument lists, so every
# argument is precomputed into a local variable before the call.
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
. 'C:\Users\libby\Default Project\tools\AirDroneTexLib.ps1'

$ShipTex = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
$blue = (0x00 -shl 16) -bor (0x57 -shl 8) -bor 0xB7
$yellow = (0xFF -shl 16) -bor (0xD7 -shl 8) -bor 0x00
$report = New-Object System.Collections.Generic.List[string]

function LoadTex([string]$n) {
  $p = Join-Path $ShipTex $n
  if (-not (Test-Path $p)) { throw "missing source texture: $p" }
  return (ReadTga $p)
}
function SaveTex([string]$n, [int[]]$px, [int]$w, [int]$h, [string]$note) {
  $p = Join-Path $ShipTex $n
  $sz = WriteTga32 $p $w $h $px
  $script:report.Add(('{0,-22} {1,7} bytes  {2}' -f $n, $sz, $note))
  return $sz
}

# ============================================================ Z1: FPV drone (carbon quad)
# Near-black graphite carbon-fibre frame with blue/yellow arm identification bands.
$s = LoadTex 'ukr_avrepairdr.tga'
$W = $s.W; $H = $s.H
$d = ToMaterial $s.Px $W $H 30 32 35 0.92 1.05
$d = AddWeave $d $W $H
$d = AddGrain $d $W $H 4 11
$X1 = $W - 1
$ya = [int]($H * 0.10); $yb = [int]($H * 0.145)
FillRect $d $W $H 0 $ya $X1 $yb $blue 0.82
$ya2 = [int]($H * 0.155); $yb2 = [int]($H * 0.18)
FillRect $d $W $H 0 $ya2 $X1 $yb2 $yellow 0.82
SaveTex 'ukr_z1drone.tga' $d $W $H 'FPV: graphite carbon weave, blue+yellow arm bands' | Out-Null
$dd = Charred $d $W $H 0.55 8 13
SaveTex 'ukr_z1drone_d.tga' $dd $W $H 'FPV damaged: charred carbon' | Out-Null

# ============================================================ C4: Bober fibre-optic drone
# Same carbon airframe plus the defining 2024+ Ukrainian detail: the fibre-optic SPOOL -
# a slung cylinder with wound-fibre lines and cylindrical shading.
$s = LoadTex 'ukr_avrepairdr.tga'
$W = $s.W; $H = $s.H
$d = ToMaterial $s.Px $W $H 26 28 31 0.94 1.05
$d = AddWeave $d $W $H
$d = AddGrain $d $W $H 4 23
$sy0 = [int]($H * 0.42); $sy1 = [int]($H * 0.60)
$span = $sy1 - $sy0
if ($span -lt 1) { $span = 1 }
for ($y = $sy0; $y -le $sy1; $y++) {
  $v = ($y - $sy0) / [double]$span
  $shade = 0.55 + 0.85 * [Math]::Sin([Math]::PI * $v)
  $baseR = [int](0x4A * $shade)
  $baseG = [int](0x50 * $shade)
  $baseB = [int](0x58 * $shade)
  $wind = 0
  if (($y % 3) -eq 0) { $wind = -14 }
  for ($x = 0; $x -lt $W; $x++) {
    $i = $y * $W + $x
    $c = $d[$i]
    $a = ChA $c
    if ($a -eq 0) { continue }
    $rr = Clamp255 ($baseR + $wind)
    $gg = Clamp255 ($baseG + $wind)
    $bb = Clamp255 ($baseB + $wind)
    $d[$i] = ($a -shl 24) -bor ($rr -shl 16) -bor ($gg -shl 8) -bor $bb
  }
}
$X1 = $W - 1
$c0 = $sy0 - 4; $c1 = $sy0 - 1
FillRect $d $W $H 0 $c0 $X1 $c1 0x22262B 0.88
$c2 = $sy1 + 1; $c3 = $sy1 + 4
FillRect $d $W $H 0 $c2 $X1 $c3 0x22262B 0.88
$ba = [int]($H * 0.09); $bb2 = [int]($H * 0.125)
FillRect $d $W $H 0 $ba $X1 $bb2 $blue 0.84
$ba2 = [int]($H * 0.135); $bb3 = [int]($H * 0.16)
FillRect $d $W $H 0 $ba2 $X1 $bb3 $yellow 0.84
SaveTex 'ukr_c4bober.tga' $d $W $H 'Bober: carbon + fibre-optic spool cylinder (flanged, wound)' | Out-Null
$dd = Charred $d $W $H 0.55 8 29
SaveTex 'ukr_c4bober_d.tga' $dd $W $H 'Bober damaged: charred' | Out-Null

# ============================================================ E1: Abrams turret cope cage
# Steel Front standard: even slat pitch, welded frame, mounting feet. Steel tone is lifted
# above the olive hull so the cage reads as an add-on layer, not sculpted armour.
$s = LoadTex 'ukr_avleopard.tga'
$W = $s.W; $H = $s.H
$d = ToMaterial $s.Px $W $H 78 82 66 0.58 1.02
AddSlatGrid $d $W $H 16 20 3 0x787D78 0.64
$d = AddGrain $d $W $H 4 31
$X1 = $W - 1
FillRect $d $W $H 0 0 $X1 7 0x8A8F86 0.60
SaveTex 'ukr_e1turret.tga' $d $W $H 'Abrams turret: steel cope-cage slat screen + mounting feet' | Out-Null
$dd = Charred $d $W $H 0.60 6 37
SaveTex 'ukr_e1turret_d.tga' $dd $W $H 'Abrams turret damaged: charred cage' | Out-Null

# ============================================================ Y1: HIMARS truck (real)
# Olive-drab hull, graphite GMLRS pod band, blue/yellow identification bands.
$s = LoadTex 'ukr_uvscudlchr.tga'
$W = $s.W; $H = $s.H
$d = ToMaterial $s.Px $W $H 74 78 56 0.72 1.04
$d = AddGrain $d $W $H 5 41
$X1 = $W - 1
$p0 = [int]($H * 0.18); $p1 = [int]($H * 0.34)
FillRect $d $W $H 0 $p0 $X1 $p1 0x3A3F42 0.74
$b0 = [int]($H * 0.36); $b1 = [int]($H * 0.385)
FillRect $d $W $H 0 $b0 $X1 $b1 $blue 0.88
$b2 = [int]($H * 0.392); $b3 = [int]($H * 0.417)
FillRect $d $W $H 0 $b2 $X1 $b3 $yellow 0.88
SaveTex 'ukr_y1himars.tga' $d $W $H 'HIMARS: olive drab, graphite pod band, blue/yellow id bands' | Out-Null
$dd = Charred $d $W $H 0.56 6 43
SaveTex 'ukr_y1himars_d.tga' $dd $W $H 'HIMARS damaged: charred' | Out-Null

# ============================================================ Y1: decoy (SEPARATE asset)
# Plywood/inflatable HIMARS decoy: pale flat tan, visible ply seams, contrast collapsed,
# no weathering depth - "almost right at a distance" is the whole point of the real thing.
$d = ToMaterial $s.Px $W $H 196 170 122 0.90 0.55
for ($y = 0; $y -lt $H; $y++) {
  for ($x = 0; $x -lt $W; $x++) {
    $i = $y * $W + $x
    $c = $d[$i]
    $a = ChA $c
    if ($a -eq 0) { continue }
    $r = [int](196 + ((ChR $c) - 196) * 0.22)
    $g = [int](170 + ((ChG $c) - 170) * 0.22)
    $b = [int](122 + ((ChB $c) - 122) * 0.22)
    $d[$i] = ($a -shl 24) -bor ((Clamp255 $r) -shl 16) -bor ((Clamp255 $g) -shl 8) -bor (Clamp255 $b)
  }
}
for ($y = 0; $y -lt $H; $y++) {
  $my = ($y % 32)
  for ($x = 0; $x -lt $W; $x++) {
    $mx = ($x % 32)
    if (($mx -ge 2) -and ($my -ge 2)) { continue }
    $i = $y * $W + $x
    $c = $d[$i]
    $a = ChA $c
    if ($a -eq 0) { continue }
    $d[$i] = ($a -shl 24) -bor (150 -shl 16) -bor (126 -shl 8) -bor 88
  }
}
SaveTex 'ukr_y1decoy.tga' $d $W $H 'decoy: flat plywood tan + ply seams (no model uses it yet)' | Out-Null

# ============================================================ J1: MiG-29 airframe
# Ukrainian air-force grey-blue with a blue/yellow fin band.
$s = LoadTex 'ukr_nvmig.tga'
$W = $s.W; $H = $s.H
$d = ToMaterial $s.Px $W $H 106 118 132 0.80 1.02
$d = AddGrain $d $W $H 4 53
$X1 = $W - 1
$f0 = [int]($H * 0.06); $f1 = [int]($H * 0.105)
FillRect $d $W $H 0 $f0 $X1 $f1 $blue 0.87
$f2 = [int]($H * 0.11); $f3 = [int]($H * 0.155)
FillRect $d $W $H 0 $f2 $X1 $f3 $yellow 0.87
SaveTex 'ukr_j1mig.tga' $d $W $H 'MiG-29: grey-blue airframe, blue/yellow fin bands' | Out-Null
$dd = Charred $d $W $H 0.58 6 59
SaveTex 'ukr_j1mig_d.tga' $dd $W $H 'MiG-29 damaged: charred' | Out-Null

''
'=== generated ==='
$report | ForEach-Object { $_ }
