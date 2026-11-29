$ErrorActionPreference='Stop'
. (Join-Path 'tools' 'W3DRender.ps1')
$sw=[System.Diagnostics.Stopwatch]::StartNew()
$r = Invoke-W3DRender -Model 'mod\uk\Art\W3D\UKRL2TANK.w3d' -TexDir 'mod\uk\Art\Textures' -Hide 'UKRL2TANK.L2MISSLERACK01' -W 240 -H 192 -Az 205 -El 30 -Fill 0.86 -Amb 0.50 -Key 0.80 -FillL 0.35 -Sharpen 0.85 -Outline 1 -Scene 'dusk' -Rim 0.38
Write-Host ("OK ms={0} W={1} H={2} px={3} faces={4} meshes={5} miss={6}" -f $sw.ElapsedMilliseconds,$r.W,$r.H,$r.Px.Length,$r.Faces,$r.MeshesUsed,$r.TexturesMissing)
Write-Host ("notes: " + $r.Notes)
