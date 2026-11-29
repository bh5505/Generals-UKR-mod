# cleanup: remove one-off debug scripts, keep the pipeline + skeleton extraction tools
$del = @(
  'tools\B07-Test.ps1', 'tools\B07-Test2.ps1', 'tools\B07-Test3.ps1', 'tools\B07-Test4.ps1',
  'tools\B07-Test5.ps1', 'tools\B07-Test6.ps1', 'tools\B07-Test7.ps1',
  'tools\B07-DumpTree.ps1', 'tools\B07-DumpHeader.ps1', 'tools\B07-DumpHnod.ps1',
  'tools\B07-SkelTest.ps1', 'tools\B07-MeshBox.ps1', 'tools\B07-ScanHier.ps1',
  'tools\B07-UvRaw.ps1', 'tools\B07-PassDump2.ps1', 'tools\B07-TexList.ps1',
  'tools\B07-TgaHdr.ps1', 'tools\B07-TexSample.ps1', 'tools\B07-TexPng.ps1', 'tools\B07-RefCrop.ps1',
  'tools\B07-GetSkel.ps1',
  'mod\work\ui\B07-ExtractModels.ps1', 'mod\work\ui\B07-CheckModels.ps1',
  'mod\work\ui\B07-TexList.ps1', 'mod\work\ui\B07-TgaHdr.ps1'
)
foreach ($f in $del) {
  if (Test-Path $f) { Remove-Item $f -Force; Write-Host ('removed ' + $f) }
}
Write-Host '--- kept ---'
Get-ChildItem tools\B07-*.ps1, tools\W3DRender*.cs, mod\work\ui\B07-identities.tsv | ForEach-Object { Write-Host ('  ' + $_.Name) }
# final sheet sanity
foreach ($t in @('mod\uk\Art\Textures\ukr_ui_portraits.tga', 'mod\uk\Art\Textures\ukr_ui_cameos.tga')) {
  $i = Get-Item $t
  Write-Host ($i.Name + '  ' + $i.Length + ' bytes  ' + $i.LastWriteTime)
}
