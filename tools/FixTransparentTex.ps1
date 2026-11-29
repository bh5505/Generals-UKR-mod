# FixTransparentTex.ps1 - repair shipped ukr_*.tga textures whose alpha channel is entirely zero.
#
# WHY: some base game DXT5 textures carry an all-zero alpha block (e.g. pmconsup01, pmcargo02,
# utconcroof_es, utslab03_es). EnsureTextures recolours faithfully, so the defect is inherited and we ship
# a 100%-transparent texture. The mesh then renders invisible wherever the shader honours alpha.
#
# Fix: set alpha to 255 ONLY. RGB is left byte-identical, so this cannot change colour.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$fixed = 0
foreach ($f in (Get-ChildItem $Dir -Filter '*.tga' | Sort-Object Name)) {
  $b = [System.IO.File]::ReadAllBytes($f.FullName)
  if ($b[2] -ne 2) { continue }           # uncompressed truecolour only
  if ($b[16] -ne 32) { continue }         # 32bpp only
  $off = 18 + $b[0]
  $amax = 0
  for ($i = $off + 3; $i -lt $b.Length; $i += 4) { if ($b[$i] -gt $amax) { $amax = $b[$i]; if ($amax -gt 0) { break } } }
  if ($amax -ne 0) { continue }
  if (-not $DryRun) {
    for ($i = $off + 3; $i -lt $b.Length; $i += 4) { $b[$i] = 255 }
    [System.IO.File]::WriteAllBytes($f.FullName, $b)
  }
  $fixed++
  '{0,-28} alpha 0 -> 255 (RGB untouched)' -f $f.Name
}
"transparent textures repaired: $fixed"
