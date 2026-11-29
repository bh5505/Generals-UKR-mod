. (Join-Path $PSScriptRoot 'W3DRender.ps1')
foreach ($j in @(
  @{ n = 'sc-tech'; m = 'UKRV1TECH.w3d'; az = 205; el = 30; sc = 'dusk' },
  @{ n = 'sc-mig';  m = 'UKRJ1MIG.w3d';  az = 200; el = 26; sc = 'cool' },
  @{ n = 'sc-cc';   m = 'UkrCmdHQ.w3d';  az = 205; el = 24; sc = 'dusk' }
)) {
  $r = Invoke-W3DRender -Model ('mod\uk\Art\W3D\' + $j.m) -TexDir 'mod\uk\Art\Textures' -W 240 -H 192 `
        -Az $j.az -El $j.el -Fill 0.86 -Horizon 0.55 -Amb 0.48 -Key 0.85 -FillL 0.35 -Rim 0.38 `
        -Sharpen 0.6 -Outline 1 -Scene $j.sc -Hide 'UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'
  Save-W3DRenderPng -Result $r -Path ('mod\work\ui\render\' + $j.n + '.png') -Scale 2
  Write-Host ($j.n + ': ' + $r.Notes)
}
