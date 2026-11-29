# MakeUkrTextures.ps1 - generate the Ukrainian livery TGA set for the CC models.
# Output: mod\uk\Art\Textures\ukr_<name>.tga (32-bit, bottom-up TGA)
# Sources: base textures extracted to mod\work\txextract (recolor), or synthesized flat.
param(
  [string]$WorkDir = 'C:\Users\libby\Default Project\mod\work',
  [string]$OutDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$tx = Join-Path $WorkDir 'txextract\Art\Textures'
New-Item -ItemType Directory -Force $OutDir | Out-Null

$blue   = (0x57 -shl 16) -bor (0x00 -shl 8) -bor 0xB7   # 0x000057B7: R0 G87 B183
$yellow = (0xFF -shl 16) -bor (0xD7 -shl 8) -bor 0x00

# entry: name (model texture name, without .tga) | source dds/tga | mode
# mode: livery | emblem | fire | coplight | damage | beam | gradient
$spec = @(
  @('GStlth',        (Join-Path $tx 'gstlth.dds'),      'emblem'),
  @('ZHCA_GStlth',   (Join-Path $tx 'zhca_gstlth.tga'), 'emblem'),
  @('UTCloth2_D',    (Join-Path $tx 'utcloth2_d.dds'),  'livery'),
  @('UTLilWall_D',   (Join-Path $tx 'utlilwall_d.dds'), 'livery'),
  @('UTLilWall_F',   (Join-Path $tx 'utlilwall_f.dds'), 'livery'),
  @('UTWall_D',      (Join-Path $tx 'utwall_d.dds'),    'livery'),
  @('UTWallEG',      (Join-Path $tx 'utwalleg.dds'),    'livery'),
  @('UTWallg_D',     (Join-Path $tx 'utwallg_d.dds'),   'livery'),
  @('UTWallg_E',     (Join-Path $tx 'utwallg_e.dds'),   'livery'),
  @('UTWallg_N',     (Join-Path $tx 'utwallg_n.dds'),   'livery'),
  @('Housecolor2',   $null,                             'livery'),
  @('CTCrateBoxes',  $null,                             'livery'),
  @('NTBarracksSlab',$null,                             'livery'),
  @('NTMetalbits01', $null,                             'livery'),
  @('NTMetalbits02', $null,                             'livery'),
  @('PMBarbwire2',   $null,                             'livery'),
  @('PMSandbags2',   $null,                             'livery'),
  @('PMSandbags2_D', $null,                             'livery'),
  @('UBDome',        $null,                             'livery'),
  @('UBDome_D',      $null,                             'livery'),
  @('UBPalSlab_E',   $null,                             'livery'),
  @('UTCloth',       $null,                             'livery'),
  @('UTCloth2_E',    $null,                             'livery'),
  @('UTColumn',      $null,                             'livery'),
  @('UTColumn_E',    $null,                             'livery'),
  @('UTConcRoof',    $null,                             'livery'),
  @('UTConcRoof_D',  $null,                             'livery'),
  @('UTConcRoof_E',  $null,                             'livery'),
  @('UTCrate',       $null,                             'livery'),
  @('UTCrate_R',     $null,                             'livery'),
  @('UTDoor',        $null,                             'livery'),
  @('UTGrill',       $null,                             'livery'),
  @('UTLilWall',     $null,                             'livery'),
  @('UTSlab03',      $null,                             'livery'),
  @('UTSlab03_D',    $null,                             'livery'),
  @('UTSlab03_E',    $null,                             'livery'),
  @('UTWall',        $null,                             'livery'),
  @('UTWall2',       $null,                             'livery'),
  @('UTWall2_D',     $null,                             'livery'),
  @('UTWallg',       $null,                             'livery'),
  @('UTWoodStake',   $null,                             'livery'),
  @('ATGradient',    $null,                             'gradient'),
  @('CBDamageBits01',$null,                             'damage'),
  @('Coplight4',     $null,                             'coplight'),
  @('Lightbeam',     $null,                             'beam'),
  @('UTCampfire',    $null,                             'fire')
)

$synSize = 128
$count = 0
foreach ($s in $spec) {
  $name = $s[0]; $src = $s[1]; $mode = $s[2]
  $w = $synSize; $h = $synSize
  $px = $null; $alphaMask = $null
  if ($src) {
    if ($src -like '*.tga') {
      $r = ReadTga $src; $w = $r.W; $h = $r.H; $px = $r.Px
    } else {
      $r = ReadDds $src; $w = $r.W; $h = $r.H; $px = $r.Levels[0]
    }
    if ($mode -eq 'emblem') {
      $alphaMask = New-Object 'int[]' $px.Count
      for ($i = 0; $i -lt $px.Count; $i++) { $alphaMask[$i] = (($px[$i] -shr 24) -band 0xFF) -shl 24 }
      $px = DrawTrident $w $h $alphaMask $yellow $blue
    } else {
      $px = RecolorArray $px $w $h
    }
  } else {
    if ($null -eq $px) { $px = New-Object 'int[]' ($w * $h) }
    switch ($mode) {
      'livery'   { $px = RecolorArray (NewFlat $w $h 128 128 128) $w $h }
      'gradient' {
        # soft ambient ramp: brighter at top
        for ($y = 0; $y -lt $h; $y++) {
          $t = [double]$y / ($h - 1)
          $L = [int](200 - 60 * $t)
          for ($x = 0; $x -lt $w; $x++) { $px[$y * $w + $x] = (0xFF000000) -bor ($L -shl 16) -bor ($L -shl 8) -bor $L }
        }
      }
      'damage'   { $px = RecolorArray (NewFlat $w $h 92 82 70) $w $h }
      'coplight' { $px = RecolorArray (NewFlat $w $h 235 220 150) $w $h }
      'beam'     {
        for ($y = 0; $y -lt $h; $y++) {
          $t = [Math]::Abs([double]$y / ($h - 1) - 0.5) * 2   # 0 at center
          $L = [int](255 * (1 - 0.65 * $t))
          $R = [int](255 * (1 - 0.10 * $t)); $G = [int](244 * (1 - 0.16 * $t)); $B = [int](200 * (1 - 0.25 * $t))
          for ($x = 0; $x -lt $w; $x++) { $px[$y * $w + $x] = (0xFF000000) -bor ($R -shl 16) -bor ($G -shl 8) -bor $B }
        }
      }
      'fire'     { $px = RecolorArray (NewFlat $w $h 230 150 40) $w $h }
    }
  }
  $out = Join-Path $OutDir ("ukr_{0}.tga" -f $name.ToLower())
  $sz = WriteTga32 $out $w $h $px
  $count++
  "{0,-16} {1,4}x{2,-4} {3}  {4} bytes" -f $name, $w, $h, $mode, $sz
}
"done: $count textures -> $OutDir"
