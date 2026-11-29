# R04-Pose.ps1 - list the animation names in a model and render each candidate pose at frame 0,
# so posing can be judged by looking rather than assumed.
param(
  [string]$Model = 'UKRI1REBEL.w3d',
  [string]$Skeleton = '',
  [string]$Hide = '',
  [string]$OutDir = 'mod\work\ui\render\r04pose',
  [double]$Az = 210, [double]$El = 12, [double]$Fill = 0.94, [double]$Focal = 6.0,
  [int]$MaxPose = 8
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skp = ''
if ($Skeleton) { $skp = Join-Path 'mod\work\ui\render\skel' $Skeleton }
$mp = Join-Path $w3d $Model

# ask the library which poses it parsed
$md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp, $skp)
$names = @($md.AnimNames)
Write-Host ('animations parsed: ' + $names.Count + ' -> ' + ($names -join ', '))
if ($names.Count -eq 0 -and -not $Pose) { Write-Host 'NO POSES AVAILABLE'; exit 0 }

$list = @('')   # bind pose first for comparison
foreach ($n in $names) { if ($list.Count -le $MaxPose) { $list += $n } }

$i = 0
foreach ($pz in $list) {
  $tag = 'bind'
  if ($pz) { $tag = ('p' + $i + '_' + ($pz -replace '[^A-Za-z0-9_]', '')) }
  $r = Invoke-W3DRender -Model $mp -TexDir $tex -Skeleton $skp -Hide $Hide `
        -W 300 -H 240 -Az $Az -El $El -Fill $Fill -Horizon 0.55 `
        -Amb 0.78 -Key 0.85 -FillL 0.42 -Cap 205 -Sharpen 0.5 -Outline 1 `
        -Scene dusk -Rim 0.34 -Focal $Focal -Smooth 1 -BgTone 1 -GroundBlur 0.6 -Pose $pz
  Save-W3DRenderPng -Result $r -Path (Join-Path $OutDir ($tag + '.png'))
  Write-Host ('{0,-28} faces={1,-5} notes={2}' -f $tag, $r.Faces, $r.Notes)
  $i++
}
