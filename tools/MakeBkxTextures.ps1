# MakeBkxTextures.ps1 - authors the UKRBKX Ukrainian-barracks texture set.
#
# Compiles mod\work\ukw3d\BkxPaint.cs once, then calls it per texture: the same algorithms in
# PowerShell take ~8 minutes per 256x256 sheet on this build (measured), which is unusable, and
# this PS build also breaks @(...)+ array/literal semantics and nested-function scoping.
#
# Design rules (measurements: mod\work\ukw3d\UKRBKX-FINDINGS.md):
#  * Khata = whitewashed lime walls + #0057B7 painted trim. Core Ukrainian cue.
#  * NO GOLD. The DOME mesh is 2 rings + a thin needle, so it gets timber shingle + a steel
#    mast tip, never a gilt onion cap.
#  * Wall sheets are authored VERTICALLY SYMMETRIC so a mirrored/ambiguous V on the donor mesh
#    cannot move a trim band to the wrong end. Bands live only on V-controlled meshes.
#  * Every output name is NEW (ukr_bkx_*) -> nothing shared with the other 35-193 shipped
#    models is overwritten and the swap stays reversible.
param(
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PrevDir = 'C:\Users\libby\Default Project\mod\artwork\barracks-ukrainian',
  [string]$ManifestPath = 'C:\Users\libby\Default Project\mod\artwork\barracks-ukrainian\manifest.txt',
  [int]$PrevSize = 384
)
$ErrorActionPreference = 'Stop'
. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
foreach ($d in @($OutDir, $PrevDir)) { if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force $d | Out-Null } }

$cs = Join-Path $PSScriptRoot '..\mod\work\ukw3d\BkxPaint.cs'
$cs = [System.IO.Path]::GetFullPath($cs)
if (-not (Test-Path $cs)) { throw "missing painter source: $cs" }
Add-Type -Path $cs -ReferencedAssemblies 'System.dll'
$P = [Bkx.Paint]

Add-Type -AssemblyName System.Drawing

$rows = New-Object System.Collections.Generic.List[object]

function SaveTex([string]$name, [int[]]$px, [int]$w, [int]$h, [string]$depict) {
  $path = Join-Path $OutDir ($name + '.tga')
  $bytes = WriteTga32 $path $w $h $px
  $rw = ReadTga $path
  if ($rw.W -ne $w -or $rw.H -ne $h) { throw "readback size mismatch on $name" }
  $same = $true
  for ($i = 0; $i -lt $px.Length; $i++) { if ($rw.Px[$i] -ne $px[$i]) { $same = $false; break } }
  if (-not $same) { throw "readback pixel mismatch on $name (TGA writer/orientation bug)" }

  # 384px PNG preview (nearest-neighbour so stitches stay legible)
  $scale = [Math]::Min(1.0, $PrevSize / [double][Math]::Max($w, $h))
  $pw = [int]([Math]::Round($w * $scale)); $ph = [int]([Math]::Round($h * $scale))
  if ($pw -lt 1) { $pw = 1 }; if ($ph -lt 1) { $ph = 1 }
  $bmp = New-Object System.Drawing.Bitmap($pw, $ph)
  for ($y = 0; $y -lt $ph; $y++) {
    $sy = [int]($y * $h / [double]$ph); if ($sy -ge $h) { $sy = $h - 1 }
    for ($x = 0; $x -lt $pw; $x++) {
      $sx = [int]($x * $w / [double]$pw); if ($sx -ge $w) { $sx = $w - 1 }
      $c = $px[$sy * $w + $sx]
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
    }
  }
  $bmp.Save((Join-Path $PrevDir ($name + '.png')), [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()

  # measured stats
  $sr = 0.0; $sg = 0.0; $sb = 0.0; $sa = 0.0; $amn = 255; $amx = 0
  for ($i = 0; $i -lt $px.Length; $i++) {
    $c = $px[$i]
    $sr += ($c -shr 16) -band 0xFF; $sg += ($c -shr 8) -band 0xFF; $sb += $c -band 0xFF
    $av = ($c -shr 24) -band 0xFF; $sa += $av
    if ($av -lt $amn) { $amn = $av }; if ($av -gt $amx) { $amx = $av }
  }
  $n = [double]$px.Length
  $rows.Add([pscustomobject]@{
    Name = $name; W = $w; H = $h; Bytes = $bytes
    R = $sr / $n; G = $sg / $n; B = $sb / $n; AMin = $amn; AMax = $amx
    Depict = $depict
  })
  '{0,-25} {1,3}x{2,-3} {3,7}B  mean=({4,3:F0},{5,3:F0},{6,3:F0})  a[{7,3},{8,3}]' -f $name, $w, $h, $bytes, ($sr / $n), ($sg / $n), ($sb / $n), $amn, $amx
}

# ------------------------------- the set -------------------------------
SaveTex 'ukr_bkx_whitewash'  ($P::Whitewash(256, 256))      256 256 'khata whitewashed lime-plaster wall: warm off-white, lime bloom, brush streaks, symmetric damp splash band'
SaveTex 'ukr_bkx_whitewash_shade' ($P::WhitewashShade(128, 128)) 128 128 'whitewash one shade darker, for recessed/reveal faces (gives the facade depth)'
SaveTex 'ukr_bkx_bluetrim'   ($P::BlueTrim(128, 128))      128 128 'official #0057B7 painted khata blue trim, matte, horizontal brush drag'
SaveTex 'ukr_bkx_shingle'    ($P::Shingle(256, 256))       256 256 'Carpathian tserkva timber shingle: staggered 16px courses, warm brown-grey, rain streak + lichen, matte, NO gold'
SaveTex 'ukr_bkx_maststeel'  ($P::MastSteel(64, 64))         64  64 'dark galvanised steel for the cupola apex mast/antenna (replaces the gold needle)'
SaveTex 'ukr_bkx_vyshyvanka' ($P::Vyshyvanka(256, 256))    256 256 'vyshyvanka cross-stitch frieze: 8-point ruzha stars + berehynia rhombus row + diamond ladder, red #C01B21 and blue #0057B7 on whitewash'
SaveTex 'ukr_bkx_tryzub'     ($P::Tryzub(128, 128))        128 128 'tryzub (Ukrainian trident) relief plaque, official blue on a whitewash field, symmetric'
SaveTex 'ukr_bkx_canvas'     ($P::Canvas($false, 128, 128)) 128 128 'weathered olive canvas: woven twill, mud stains, sun-bleach, stitched seams + grommets'
SaveTex 'ukr_bkx_canvas_d'   ($P::Canvas($true, 128, 128))  128 128 'darker mud-dragged olive canvas for the low/ground tarps'
SaveTex 'ukr_bkx_camonet'    ($P::CamoNet(8, 2, 64, 64))      64  64 'weathered olive camo netting 43.8% coverage (matches WIREY donor density)'
SaveTex 'ukr_bkx_camonet_1'  ($P::CamoNet(11, 1, 64, 64))     64  64 'weathered olive camo netting 17.4% coverage (matches WIREY1 donor density)'
SaveTex 'ukr_bkx_camonet_2'  ($P::CamoNet(13, 2, 64, 64))     64  64 'weathered olive camo netting 28.4% coverage (matches WIREY2 donor density)'
SaveTex 'ukr_bkx_maststeel'  ($P::MastSteel(64, 64))         64  64 'dark galvanised steel for antenna/finial details (no gold anywhere)'
SaveTex 'ukr_bkx_shutter'    ($P::Shutter(128, 128))       128 128 'louvred timber shutter painted khata blue with a dark timber frame'
SaveTex 'ukr_bkx_door'       ($P::Door(128, 128))          128 128 'plank door painted khata blue, visible grain, iron strap hinges + rivets, ring handle'
SaveTex 'ukr_bkx_timber'     ($P::Timber(128, 128))        128 128 'weathered timber grain with knots (posts, well cribbing, pole work)'
SaveTex 'ukr_bkx_eavetrim'   ($P::EaveTrim(256, 32))       256  32 'blue eave band with whitewash scalloped drip moulding (pidzachist)'
SaveTex 'ukr_bkx_slab'       ($P::Slab(128, 128))          128 128 'pale concrete plinth/apron with pores and a symmetric ground-splash up-stand'
SaveTex 'ukr_bkx_roof'       ($P::Roof(128, 128))          128 128 'dark grey standing-seam metal roof deck, sparse rust accent, rain streaks'
SaveTex 'ukr_bkx_sandbag'    ($P::Sandbag(128, 128))       128 128 'hessian sandbag weave, buff, staggered bag seams (sandbagged entrance)'
SaveTex 'ukr_bkx_plankfence' ($P::PlankFence(128, 128))    128 128 'pointed timber palisade planks (Cossack-Sich revetment) for the ground berm'
SaveTex 'ukr_bkx_wellwater'  ($P::WellWater(64, 64))         64  64 'krynytsia shaft seen from above: wet timber cribbing, moss, dark water. NOTE flat 4-tri mesh: ground decal only'
SaveTex 'ukr_bkx_redmetal'   ($P::RedMetal(128, 128))       128 128 'dry red-oxide metal for small brackets - weathering accent, deliberately not GLA rust-red'
SaveTex 'ukr_bkx_plywood'    ($P::Plywood(128, 128))        128 128 'pale flat plywood decoy panel, visible sheet seams and screw heads, deliberately too clean'
SaveTex 'ukr_bkx_domecap'  ($P::DomeCap(256, 256))       256 256 'Carpathian cupola cap: timber shingle courses on the lower 48% of V, dark steel mast/finial above. NO gold.'
SaveTex 'ukr_bkx_gable'    ($P::GablePanel(256, 256))    256 256 'gable panel: whitewash + centred blue tryzub plaque (the gable is the one confirmed V-controlled facade surface)'

# ------------------------------------------------------------------------------
# Spares: authored so the integrator has options, but not referenced by UKRBKX.w3d.
# Moved OUT of the live texture dir so they never bloat the packed archive.
# ------------------------------------------------------------------------------
$spareDir = Join-Path $PrevDir 'spares'
if (-not (Test-Path $spareDir)) { New-Item -ItemType Directory -Force $spareDir | Out-Null }
foreach ($s in @('ukr_bkx_eavetrim', 'ukr_bkx_maststeel', 'ukr_bkx_plankfence', 'ukr_bkx_shingle', 'ukr_bkx_redmetal', 'ukr_bkx_tryzub')) {
  $live = Join-Path $OutDir ($s + '.tga')
  if (Test-Path $live) { Move-Item $live (Join-Path $spareDir ($s + '.tga')) -Force }
}

# ------------------------------- report -------------------------------
''
'=== authored ==='
"{0,-25} {1,8} {2,10}  {3}" -f 'name', 'size', 'bytes', 'meanRGB'
foreach ($r in $rows) {
  '{0,-25} {1,3}x{2,-3} {3,8}  ({4,3:F0},{5,3:F0},{6,3:F0})' -f $r.Name, $r.W, $r.H, $r.Bytes, $r.R, $r.G, $r.B
}
''
"textures: $($rows.Count)"

$tab = [string][char]9
$mf = New-Object System.Collections.Generic.List[string]
$mf.Add('# UKRBKX Ukrainian barracks textures - authored 2026-11-27, all procedural.')
$mf.Add('# Values below are measured from the written TGA (read back and byte-compared by')
$mf.Add('# tools\MakeBkxTextures.ps1). 384px PNG previews sit beside this file.')
$mf.Add('# name' + $tab + 'size' + $tab + 'bytes' + $tab + 'meanRGB' + $tab + 'alpha[min,max]' + $tab + 'depicts')
foreach ($r in $rows) {
  $mf.Add(('{0}{1}{2}x{3}{1}{4}{1}{5:F0},{6:F0},{7:F0}{1}{8},{9}{1}{10}' -f $r.Name, $tab, $r.W, $r.H, $r.Bytes, $r.R, $r.G, $r.B, $r.AMin, $r.AMax, $r.Depict))
}
[System.IO.File]::WriteAllLines($ManifestPath, $mf, (New-Object System.Text.UTF8Encoding($false)))
"manifest -> $ManifestPath"
