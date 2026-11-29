# AD9-btncensus.ps1 - final ButtonImage art-language census across every BUILD button.
# Resolves ButtonImage -> MappedImage -> Texture, and classifies by the texture that ships.
# FIVE families, not two:
#   GEN      ukr_port_*.tga          128x128  photographic render
#   PORT     ukr_ui_portraits.tga    1024x1024 120x96 SelectPortrait stencil sheet
#   CAMEO    ukr_ui_cameos.tga       512x512   60x48  button stencil sheet
#   SCI60    ukr_ui_sci60.tga        512x320   60x48  science/unit/upgrade icon sheet
#   RETAIL   anything else (still base-game art)
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

$imgTex = @{}
$cur=''
foreach ($l in (Get-Content (Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'))) {
  if ($l -match '^\s*MappedImage\s+(\S+)') { $cur = $Matches[1] }
  elseif ($l -match '^\s*Texture\s*=\s*(\S+)') { $t = $Matches[1]
    if ($cur -and -not $imgTex.ContainsKey($cur)) { $imgTex[$cur] = $t } }
}
# second mapped-image file (science/portraits may be elsewhere)
foreach ($extra in (Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\MappedImages') -Recurse -File -Filter '*.ini' | Where-Object { $_.Name -ne 'UkraineMappedImages.INI' })) {
  $cur=''
  foreach ($l in (Get-Content $extra.FullName)) {
    if ($l -match '^\s*MappedImage\s+(\S+)') { $cur = $Matches[1] }
    elseif ($l -match '^\s*Texture\s*=\s*(\S+)') { $t = $Matches[1]
      if ($cur -and -not $imgTex.ContainsKey($cur)) { $imgTex[$cur] = $t } }
  }
}

function Fam([string]$tex) {
  if (-not $tex) { return 'UNRESOLVED' }
  $b = [IO.Path]::GetFileNameWithoutExtension($tex).ToLower()
  if ($b -like 'ukr_port_*')      { return 'GEN' }
  if ($b -eq 'ukr_ui_portraits')  { return 'PORT' }
  if ($b -eq 'ukr_ui_cameos')     { return 'CAMEO' }
  if ($b -eq 'ukr_ui_sci60')      { return 'SCI60' }
  return 'RETAIL'
}

$btn = @{}
foreach ($f in (Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\CommandButton') -File -Filter '*.ini')) {
  $t = Get-Content $f.FullName -Raw
  foreach ($m in [regex]::Matches($t, '(?ms)^\s*CommandButton\s+(\S+)\s*$(.*?)^\s*End\s*$')) {
    $n = $m.Groups[1].Value.Trim(); $body = $m.Groups[2].Value
    $img=''; $obj=''; $cmd=''
    if ($body -match '(?m)^\s*ButtonImage\s*=\s*(\S+)') { $img = $Matches[1] }
    if ($body -match '(?m)^\s*Object\s*=\s*(\S+)')      { $obj = $Matches[1] }
    if ($body -match '(?m)^\s*Command\s*=\s*(\S+)')     { $cmd = $Matches[1] }
    $btn[$n] = [pscustomobject]@{ Btn=$n; Image=$img; Obj=$obj; Cmd=$cmd
                                  Tex=$imgTex[$img]; Fam=(Fam $imgTex[$img]) }
  }
}

$build = $btn.Values | Where-Object { $_.Cmd -eq 'UNIT_BUILD' -and $_.Obj }
Write-Output "=== UNIT_BUILD buttons: art-language distribution ==="
$build | Group-Object Fam | Sort-Object Count -Descending |
  ForEach-Object { "  {0,-11} {1,3} buttons  ({2}%)" -f $_.Name, $_.Count, [Math]::Round(100.0*$_.Count/$build.Count,0) }
Write-Output ("  TOTAL       {0,3} UNIT_BUILD buttons" -f $build.Count)

Write-Output ''
Write-Output '=== every UNIT_BUILD button, grouped by family ==="'
foreach ($fam in @('GEN','PORT','CAMEO','SCI60','RETAIL','UNRESOLVED')) {
  $g = $build | Where-Object { $_.Fam -eq $fam } | Sort-Object Btn
  if (-not $g) { continue }
  Write-Output ''
  Write-Output ("--- {0} ({1}) ---" -f $fam, $g.Count)
  $g | ForEach-Object { Write-Output ("    {0,-46} image={1,-26} tex={2}" -f $_.Btn, $_.Image, $_.Tex) }
}
