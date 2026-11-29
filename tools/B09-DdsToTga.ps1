# B09-DdsToTga.ps1 - decode retail DDS skins and ship them as game-conformant
# 32-bit bottom-up TGAs under their ukr_ names (the Raptor/F-16 model textures).
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
. (Join-Path $proj 'tools\DdsOps.ps1')

$map = @(
  @{ Src = 'mod\work\baseart\Art\Textures\Art\Textures\avraptor.dds';   Dst = 'mod\uk\Art\Textures\ukr_avraptor.tga' },
  @{ Src = 'mod\work\baseart\Art\Textures\Art\Textures\avraptor_d.dds'; Dst = 'mod\uk\Art\Textures\ukr_avraptor_d.tga' }
)
foreach ($m in $map) {
  $dds = ReadDds (Join-Path $proj $m.Src)
  $px = $dds.Levels[0]   # largest mip
  "src $($m.Src): $($dds.W)x$($dds.H) fourCC=$($dds.Cc) mips=$($dds.Levels.Count)"
  $bytes = WriteTga32 (Join-Path $proj $m.Dst) $dds.W $dds.H $px
  "wrote $($m.Dst)  $bytes bytes"
}
