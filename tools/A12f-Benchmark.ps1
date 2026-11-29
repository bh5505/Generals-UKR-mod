# A12f-Benchmark.ps1 - rasterise the reference SVGs through the SAME pipeline as the icons,
# then measure them with the same probe. In-process (dot-source) so the buffer is a real object.
$ErrorActionPreference = 'Stop'
. 'tools\StencilLib.ps1'

Add-Type -AssemblyName PresentationCore, WindowsBase
$refs = @(
  @{ name = 'ref-unit-fpv'; svg = 'proposal\art\unit-fpv.svg' },
  @{ name = 'ref-unit-patriot'; svg = 'proposal\art\unit-patriot.svg' },
  @{ name = 'ref-unit-liutyi'; svg = 'proposal\art\unit-liutyi.svg' },
  @{ name = 'ref-unit-militia'; svg = 'proposal\art\unit-militia.svg' }
)
$outDir = 'mod\work\ui\render\stencil'
New-Item -ItemType Directory -Force -Path $outDir | Out-Null

foreach ($r in $refs) {
  # invoke the rasteriser in-process and capture its returned buffer
  $sb = [scriptblock]::Create((Get-Content 'tools\StencilFromSvg.ps1' -Raw))
  $b = & $sb -Svg $r.svg -CellW 60 -CellH 48
  if ($null -eq $b) { Write-Host ('NULL buffer for ' + $r.name); continue }
  Write-Tga32 (Join-Path $outDir ($r.name + '_60.tga')) $b
  Write-Host ('  ' + $r.name + ' -> ' + $b.w + 'x' + $b.h)
}
Write-Host ''
Write-Host '=== reference baseline (same probe) ==='
$list = Join-Path $outDir 'ref.list'
$lines = @(('cell' + "`t" + 'file'))
foreach ($r in $refs) { $lines += ($r.name + "`t" + $r.name + '_60.tga') }
$lines | Set-Content $list -Encoding ASCII
& powershell -NoProfile -ExecutionPolicy Bypass -File 'tools\StencilProbe.ps1' -CellsDir $outDir -List $list
