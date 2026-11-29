# W3DRender.ps1 - B-07 offline W3D rasterizer wrapper.
# Dot-source this, then call Invoke-W3DRender.
# Requires tools\W3DRenderLib.cs next to this file.
$ErrorActionPreference = 'Stop'

if (-not ('W3DRenderLib.Renderer' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $PSScriptRoot 'W3DRenderLib.cs'))) -ReferencedAssemblies @('System', 'System.Core') -Language CSharp
}

# Invoke-W3DRender -Model <w3d> -TexDir <dir> -W 240 -H 192 [-Hide "a b"] [-Extra "path@dx,dy,dz|..."]
# [-Az 200] [-El 33] [-Fill 0.86] [-Horizon 0.55] [-Bias 0] [-Amb 0.42] [-Key 0.62] [-FillL 0.22] [-Cap 200] [-Shadow 0.3]
# Returns RenderResult (.Px top-down RGBA, .W/.H/.Notes/.MissingList).
function Invoke-W3DRender {
  [CmdletBinding()]
  param(
    [Parameter(Mandatory=$true)][string]$Model,
    [Parameter(Mandatory=$true)][string]$TexDir,
    [int]$W = 240, [int]$H = 192,
    [string]$Hide = '',
    [string]$Extra = '',
    [double]$Az = 200.0, [double]$El = 33.0,
    [double]$Fill = 0.86, [double]$Horizon = 0.55, [double]$Bias = 0.0,
    [double]$Amb = 0.42, [double]$Key = 0.62, [double]$FillL = 0.22,
    [double]$Cap = 200.0, [double]$Shadow = 0.30,
    [int]$Dbg = 0,
    [int]$FlipV = 0,
    [string]$MeshFilter = '',
    [string]$Skeleton = '',
    [double]$Sharpen = 0.0,
    [int]$Outline = 0,
    [string]$Scene = 'dusk',
    [double]$Rim = 0.0,
    [double]$SceneSeed = 0.0,
    [double]$Focal = 3.2,
    [int]$Smooth = 0,
    [double]$BgTone = 0.0,
    [double]$GroundBlur = 0.0,
    [string]$Pose = '',
    [int]$Mask = 0,
    [int]$Bands = 0,
    [double]$UpBias = 0.0,
    [double]$SpecK = 0.0,
    [double]$SpecExp = 22.0,
    [string]$PivotRot = '',
    [double]$Desat = 0.30,
    [double]$BaseVal = 92.0
  )
  $spec = New-Object W3DRenderLib.RenderSpec
  $spec.ModelPath = $Model
  $spec.TexDir = $TexDir
  $spec.W = $W; $spec.H = $H
  $spec.HideList = $Hide
  $spec.ExtraModels = $Extra
  $spec.AzimuthDeg = $Az
  $spec.ElevationDeg = $El
  $spec.FillRatio = $Fill
  $spec.HorizonFrac = $Horizon
  $spec.TargetBiasFrac = $Bias
  $spec.Amb = $Amb
  $spec.KeyS = $Key
  $spec.FillS = $FillL
  $spec.Cap = $Cap
  $spec.ShadowStrength = $Shadow
  $spec.DebugMode = $Dbg
  $spec.FlipV = $FlipV
  $spec.MeshFilter = $MeshFilter
  $spec.SkeletonPath = $Skeleton
  $spec.Sharpen = $Sharpen
  $spec.Outline = $Outline
  $spec.Scene = $Scene
  $spec.RimS = $Rim
  $spec.SceneSeed = $SceneSeed
  $spec.FocalScale = $Focal
  $spec.SmoothShade = $Smooth
  $spec.BgTone = $BgTone
  $spec.GroundBlur = $GroundBlur
  $spec.PoseName = $Pose
  $spec.MaskOut = $Mask
  $spec.ShadeBands = $Bands
  $spec.UpBias = $UpBias
  $spec.SpecS = $SpecK
  $spec.SpecPow = $SpecExp
  $spec.PivotRots = $PivotRot
  $spec.DesatK = $Desat
  $spec.BaseVal = $BaseVal
  return [W3DRenderLib.Renderer]::Run($spec)
}

function Save-W3DRenderTga {
  param([Parameter(Mandatory=$true)]$Result, [Parameter(Mandatory=$true)][string]$Path)
  [W3DRenderLib.Renderer]::WriteTga($Path, $Result.W, $Result.H, $Result.Px)
}

function ConvertTo-Downsampled2x {
  param([Parameter(Mandatory=$true)]$Result)
  $out = New-Object PSObject
  $px = [W3DRenderLib.Renderer]::Downsample2x($Result.Px, $Result.W, $Result.H)
  $out | Add-Member -NotePropertyMembers @{ W = [int]($Result.W / 2); H = [int]($Result.H / 2); Px = $px }
  $out
}

function Save-W3DRenderPng {
  # quick preview channel (top-down RGBA buffer -> PNG)
  param([Parameter(Mandatory=$true)]$Result, [Parameter(Mandatory=$true)][string]$Path, [int]$Scale = 1)
  Add-Type -AssemblyName System.Drawing
  $w = $Result.W; $h = $Result.H
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList @($w, $h)
  $rect = New-Object System.Drawing.Rectangle -ArgumentList @(0, 0, $w, $h)
  $bmpData = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  # buffer px is RGBA; GDI+ Format32bppArgb memory layout is BGRA -> swap R and B
  $n = $w * $h * 4
  $bgra = New-Object byte[] $n
  for ($i = 0; $i -lt $n; $i += 4) {
    $bgra[$i] = $Result.Px[$i + 2]
    $bgra[$i + 1] = $Result.Px[$i + 1]
    $bgra[$i + 2] = $Result.Px[$i]
    $bgra[$i + 3] = $Result.Px[$i + 3]
  }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bmpData.Scan0, $n)
  $bmp.UnlockBits($bmpData)
  if ($Scale -gt 1) {
    $sw = $w * $Scale
    $sh2 = $h * $Scale
    $big = New-Object System.Drawing.Bitmap -ArgumentList $sw, $sh2
    $g = [System.Drawing.Graphics]::FromImage($big)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
    $g.DrawImage($bmp, 0, 0, $sw, $sh2)
    $g.Dispose()
    $bmp.Dispose()
    $bmp = $big
  }
  $bmp.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

