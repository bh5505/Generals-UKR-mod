# R04-Quality.ps1 - A/B the quality knobs added to the renderer: smooth normals, neutral
# background, telephoto focal. Renders one grid per knob so each change is attributable.
param(
  [string]$OutDir = 'mod\work\ui\render\r04q',
  [string]$Model = 'UkrCmdHQ.w3d',
  [string]$Skeleton = '',
  [string]$Hide = '',
  [double]$Az = 210, [double]$El = 26, [double]$Fill = 0.80,
  [int]$W = 300, [int]$H = 240
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skp = ''
if ($Skeleton) { $skp = Join-Path 'mod\work\ui\render\skel' $Skeleton }
$mp = Join-Path $w3d $Model

function Render-One([string]$tag, $extra) {
  $args = @{
    Model = $mp; TexDir = $tex; Skeleton = $skp; Hide = $Hide
    W = $W; H = $H; Az = $Az; El = $El; Fill = $Fill; Horizon = 0.55
    Amb = 0.72; Key = 0.95; FillL = 0.45; Cap = 210; Sharpen = 0.6; Outline = 1
    Rim = 0.30; Scene = 'dusk'
  }
  foreach ($k in $extra.Keys) { $args[$k] = $extra[$k] }
  $r = Invoke-W3DRender @args
  Save-W3DRenderPng -Result $r -Path (Join-Path $OutDir ($tag + '.png'))
  Write-Host ('{0,-26} faces={1,-5} lum {2:N0}..{3:N0}' -f $tag, $r.Faces, $r.MinLum, $r.MaxLum)
}

Render-One 'A_base'        @{ Smooth = 0; BgTone = 0; Focal = 3.2 }
Render-One 'B_smooth'      @{ Smooth = 1; BgTone = 0; Focal = 3.2 }
Render-One 'C_neutral'     @{ Smooth = 0; BgTone = 1; Focal = 3.2 }
Render-One 'D_both'        @{ Smooth = 1; BgTone = 1; Focal = 3.2 }
Render-One 'E_both_focal6' @{ Smooth = 1; BgTone = 1; Focal = 6.0 }
Render-One 'F_both_focal10' @{ Smooth = 1; BgTone = 1; Focal = 10.0 }

