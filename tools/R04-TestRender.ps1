# R04-TestRender.ps1 - render a small set of candidate subjects at 240x192 into a scratch dir,
# for quality judgement. Does NOT touch any shipped sheet or cells dir.
param(
  [string]$OutDir = 'mod\work\ui\render\r04test',
  [int]$W = 240, [int]$H = 192
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skel = 'mod\work\ui\render\skel'

# name | model | skeleton | hide | az | el | fill | scene | extra
$jobs = @(
  'himars_truck|UKRY1HIMARS.w3d|||200|28|0.92|dusk|',
  'himars_truck_q|UKRY1HIMARS.w3d|||320|22|0.92|dusk|',
  'scud_battery|UKRH1SCUD_A1.w3d|||205|24|0.86|dusk|',
  'mig|UKRJ1MIG.w3d||UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02|205|22|0.94|cool|',
  'mig_low|UKRJ1MIG.w3d||UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02|310|12|0.96|cool|',
  'rebel|UKRI1REBEL.w3d||||210|15|0.96|dusk|',
  'sab|UKRI6SAB.w3d||||230|14|0.96|dusk|',
  'hij|UKRI5HIJ.w3d||||220|14|0.96|dusk|',
  'worker|UKRW1WORKER.w3d|UIWRKR_SKL.W3D|BOX MINED_SKIN|210|15|0.96|dusk|',
  'scout|UKRC4SCOUT.w3d||||205|20|0.94|cool|',
  'spy|UKRC5SPY.w3d||||210|20|0.94|cool|',
  'liutyi|UKRC3LIUTYI.w3d||||215|20|0.94|cool|',
  'pal|UKRP1PAL.w3d||||205|26|0.86|dusk|',
  'cmdhq|UkrCmdHQ.w3d||||205|30|0.86|dusk|'
)

foreach ($j in $jobs) {
  $p = $j -split '\|'
  $name = $p[0]; $model = $p[1]; $sk = $p[2]; $hide = $p[3]
  $az = [double]$p[4]; $el = [double]$p[5]; $fill = [double]$p[6]; $scene = $p[7]
  $skp = ''
  if ($sk) { $skp = Join-Path $skel $sk }
  $r = Invoke-W3DRender -Model (Join-Path $w3d $model) -TexDir $tex -Skeleton $skp -Hide $hide `
        -W $W -H $H -Az $az -El $el -Fill $fill -Horizon 0.55 -Amb 0.55 -Key 0.85 -FillL 0.40 `
        -Cap 200 -Sharpen 0.85 -Outline 1 -Scene $scene -Rim 0.38
  if ($r.Px.Length -eq 0) { Write-Host ('FAILED ' + $name); continue }
  Save-W3DRenderPng -Result $r -Path (Join-Path $OutDir ($name + '.png'))
  Write-Host ('{0,-16} faces={1,-5} meshes={2,-3} miss={3}' -f $name, $r.Faces, $r.MeshesUsed, $r.TexturesMissing)
}
