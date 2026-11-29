# A12f-Cleanup.ps1 - remove the one-off debug/fix scripts, keep the stencil pipeline.
$del = @(
  'tools\A12f-Dbg.ps1', 'tools\A12f-Rename.ps1', 'tools\A12f-Rename2.ps1', 'tools\A12f-Rename3.ps1',
  'tools\A12f-FixLib.ps1', 'tools\A12f-Vary.ps1', 'tools\A12f-Vary2.ps1', 'tools\A12f-Vary3.ps1',
  'tools\A12f-Vary4.ps1', 'tools\A12f-Vary5.ps1', 'tools\A12f-Vary6.ps1', 'tools\A12f-Vary7.ps1',
  'tools\A12f-AddRegistry.ps1', 'tools\A12f-TestSvg.ps1', 'tools\A12f-Legibility.ps1',
  'tools\A12f-SvgEnv.ps1', 'tools\B07-SokolPortrait.ps1'
)
foreach ($f in $del) { if (Test-Path $f) { Remove-Item $f -Force; Write-Host ('removed ' + $f) } }
Write-Host ''
Write-Host '=== stencil pipeline kept ==='
Get-ChildItem 'tools\Stencil*.ps1', 'tools\A12f-Probe.ps1', 'tools\A12f-Deploy.ps1', 'tools\A12f-Templates.ps1',
  'tools\A12f-OverlayCheck.ps1', 'tools\A12f-OverlayInstall.ps1', 'tools\A12f-Legibility2.ps1',
  'tools\A12f-Benchmark.ps1', 'tools\A12f-Montage.ps1', 'tools\A12f-Report.ps1', 'tools\A12f-WideCell.ps1',
  'tools\A12f-PackWide.ps1', 'tools\A12f-Hygiene.ps1' -ErrorAction SilentlyContinue | ForEach-Object { Write-Host ('  ' + $_.Name) }
Write-Host ''
Write-Host '=== shipped sheets ==='
Get-ChildItem 'mod\uk\Art\Textures\ukr_ui_portraits.tga', 'mod\uk\Art\Textures\ukr_ui_cameos.tga',
  'mod\uk\Art\Textures\ukr_ui_sci60.tga', 'mod\uk\Art\Textures\ukr_ui_upg60.tga' | ForEach-Object {
  Write-Host ('  ' + $_.Name + '  ' + $_.Length + '  ' + $_.LastWriteTime)
}
Write-Host ''
Write-Host '=== backups preserved ==='
Get-ChildItem 'mod\work\ui\backup\*.bak' | ForEach-Object { Write-Host ('  ' + $_.Name + '  ' + $_.Length) }
Write-Host ''
Write-Host '=== montage ==='
if (Test-Path 'mod\work\ui\render\STENCIL-PASS-montage.png') { $m = Get-Item 'mod\work\ui\render\STENCIL-PASS-montage.png'; Write-Host ('  ' + $m.Name + '  ' + $m.Length + ' bytes') }
