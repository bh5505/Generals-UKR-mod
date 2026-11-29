# r6-pair.ps1 - render T-64 and T-72 at an identical camera with their REAL INI states,
# then measure the pixel difference. This answers: how different do these two tanks actually
# look on the battlefield?
param(
  [string]$OutDir = 'mod\work\review-ring\r6\render',
  [double]$Az = 205, [double]$El = 28, [double]$Fill = 0.90
)
$ErrorActionPreference='Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$guard = 0
while ($guard -lt 10 -and -not (Test-Path (Join-Path $root 'tools\W3DRender.ps1'))) { $root = Split-Path -Parent $root; $guard++ }
. (Join-Path $root 'tools\W3DRender.ps1')
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path (Split-Path -Parent $MyInvocation.MyCommand.Path) 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D'

# real INI states, transcribed from the object files
# Ukr-052 Ukr_GALightTank  : UKRL1TANK, DefaultConditionState, no hides  (L1MISSLERACK01 is visible)
# Ukr-054 Ukr_GATankScorpion: UKRL2TANK, DefaultConditionState, HideSubObject = L2MISSLERACK01
$jobs = @(
  @{ id = 'A_T64_realCameo'; model = 'UKRL1TANK.w3d'; hide = '' },
  @{ id = 'B_T72_realCameo'; model = 'UKRL2TANK.w3d'; hide = 'UKRL2TANK.L2MISSLERACK01' },
  @{ id = 'C_T72_noHide';    model = 'UKRL2TANK.w3d'; hide = '' },
  @{ id = 'D_T64_hideRack';  model = 'UKRL1TANK.w3d'; hide = 'UKRL1TANK.L1MISSLERACK01' }
)

foreach ($j in $jobs) {
  $sp = @{ Model = (Join-Path $w3d $j.model); TexDir = $tex; Hide = $j.hide
           W = 240; H = 192; Az = $Az; El = $El; Fill = $Fill; Horizon = 0.55
           Amb = 0.50; Key = 0.80; FillL = 0.35; Cap = 200.0
           Sharpen = 0.85; Outline = 1; Scene = 'dusk'; Rim = 0.38 }
  $r = Invoke-W3DRender @sp
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, 240, 192)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($j.id + '.tga')), 120, 96, $p120)
  Write-Host ("{0}: faces={1} meshes={2} miss={3}" -f $j.id, $r.Faces, $r.MeshesUsed, $r.TexturesMissing)
}

# ---- measure pairwise difference ----
function Measure-ImgDiff($p1, $p2) {
  $a = [R6Img.Img]::Load((Resolve-Path $p1).Path)
  $b = [R6Img.Img]::Load((Resolve-Path $p2).Path)
  $n = $a.W * $a.H
  $sum = 0.0; $big = 0; $max = 0
  for ($i = 0; $i -lt $n; $i++) {
    $ca = $a.A[$i]; $cb = $b.A[$i]
    $d = [Math]::Abs((($ca -shr 16) -band 0xFF) - (($cb -shr 16) -band 0xFF)) +
         [Math]::Abs((($ca -shr 8) -band 0xFF) - (($cb -shr 8) -band 0xFF)) +
         [Math]::Abs(($ca -band 0xFF) - ($cb -band 0xFF))
    $d = $d / 3.0
    $sum += $d
    if ($d -gt 20) { $big++ }
    if ($d -gt $max) { $max = $d }
  }
  return @{ mean = ($sum / $n); bigPct = (100.0 * $big / $n); max = $max }
}

Write-Host ""
Write-Host "PAIRWISE PIXEL DIFFERENCE at 120x96 (mean abs channel diff / % pixels > 20):"
$pa1 = 'A_T64_realCameo'; $pb1 = 'B_T72_realCameo'
$pa2 = 'B_T72_realCameo'; $pb2 = 'C_T72_noHide'
$pa3 = 'A_T64_realCameo'; $pb3 = 'D_T64_hideRack'
$rows = @()
$rows += [pscustomobject]@{ A = $pa1; B = $pb1; Desc = 'T-64 (as drawn) vs T-72 (as drawn) - what the player sees' }
$rows += [pscustomobject]@{ A = $pa2; B = $pb2; Desc = 'T-72 with/without the missile-rack hide' }
$rows += [pscustomobject]@{ A = $pa3; B = $pb3; Desc = 'T-64 with/without the missile-rack hide' }
foreach ($r in $rows) {
  $d = Measure-ImgDiff (Join-Path $OutDir ($r.A + '.tga')) (Join-Path $OutDir ($r.B + '.tga'))
  Write-Host ("  {0,-60} mean {1,6:N2}   >20: {2,5:N1}%   max {3,5:N0}" -f $r.Desc, $d.mean, $d.bigPct, $d.max)
}

