# MakeHoleTextures.ps1 - UKR hole-door textures (procedural v0.1, same pipeline as CC livery).
# Outputs: mod\uk\Art\Textures\ukr_undtunn.tga      (door panel: UKR livery + blue roundel + yellow trident)
#          mod\uk\Art\Textures\ukr_undtunn_d.tga    (damaged door: charred/darkened livery)
#          mod\uk\Art\Textures\ukr_houseband.tga    (door-frame band: flat official blue)
param(
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work',
  [string]$OutDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$src = Join-Path $WorkDir 'w3dhole\Textures\Art\Textures\ubundtunn_e.dds'
$r = ReadDds $src
$w = $r.W; $h = $r.H; $px = $r.Levels[0]
"source: " + (Split-Path $src -Leaf) + " " + $w + "x" + $h

$blue   = (0x00 -shl 16) -bor (0x57 -shl 8) -bor 0xB7
$yellow = (0xFF -shl 16) -bor (0xD7 -shl 8) -bor 0x00

# --- 1) door panel: UKR livery recolor + centered blue roundel with yellow trident ---
$door = RecolorArray $px $w $h
$es = 128
$mask = New-Object 'int[]' ($es * $es)
$cx = $es / 2.0
$rad = 58.0
for ($y = 0; $y -lt $es; $y++) {
  for ($x = 0; $x -lt $es; $x++) {
    $dx = $x - $cx + 0.5; $dy = $y - $cx + 0.5
    if (($dx * $dx + $dy * $dy) -le ($rad * $rad)) { $mask[$y * $es + $x] = ($blue -bor (0xFF -shl 24)) } else { $mask[$y * $es + $x] = 0 }
  }
}
$em = DrawTrident $es $es $mask $yellow $blue
$ox = [int](($w - $es) / 2); $oy = [int](($h - $es) / 2)
for ($y = 0; $y -lt $es; $y++) {
  for ($x = 0; $x -lt $es; $x++) {
    $e = $em[$y * $es + $x]
    if ((($e -shr 24) -band 0xFF) -gt 0) { $door[($oy + $y) * $w + ($ox + $x)] = $e }
  }
}
$s1 = WriteTga32 (Join-Path $OutDir 'ukr_undtunn.tga') $w $h $door
"ukr_undtunn.tga   {0} bytes" -f $s1

# --- 2) damaged door: charred (darkened) UKR livery ---
$dd = New-Object 'int[]' $px.Count
for ($i = 0; $i -lt $dd.Count; $i++) {
  $rec = $door[$i]
  $a = ($rec -shr 24) -band 0xFF
  if ($a -eq 0) { $dd[$i] = $rec; continue }
  $rr = [int]((($rec -shr 16) -band 0xFF) * 0.5)
  $gg = [int]((($rec -shr 8) -band 0xFF) * 0.45)
  $bb = [int]((($rec -band 0xFF) * 0.45) + 12)
  if ($rr -gt 255) { $rr = 255 }; if ($gg -gt 255) { $gg = 255 }; if ($bb -gt 255) { $bb = 255 }
  $dd[$i] = ($a -shl 24) -bor ($rr -shl 16) -bor ($gg -shl 8) -bor $bb
}
$s2 = WriteTga32 (Join-Path $OutDir 'ukr_undtunn_d.tga') $w $h $dd
"ukr_undtunn_d.tga {0} bytes" -f $s2

# --- 3) door-frame band: flat official blue ---
$band = NewFlat 128 128 0x00 0x57 0xB7 255
$s3 = WriteTga32 (Join-Path $OutDir 'ukr_houseband.tga') 128 128 $band
"ukr_houseband.tga {0} bytes" -f $s3
"done: 3 hole textures -> $OutDir"
