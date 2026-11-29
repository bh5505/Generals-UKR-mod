# AD-BandProbe.ps1 - does a generated source carry a vertical band artifact, measured in the
# columns that will actually SURVIVE the 60x48 cover-crop?
# A single-column jump misses a soft band boundary, so compare band means instead.
param([string]$Glob = 'mod\work\round7\out\*')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
function Lum($c) { return 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B }

'{0,-24} {1,9} {2,9} {3,9} {4,9} {5}' -f 'source', 'edgeL', 'midL', 'edge-mid', 'survives', 'verdict'
foreach ($f in @(Get-ChildItem (Join-Path $root $Glob) -File | Where-Object { $_.Extension -match '\.(jpg|png)$' } | Sort-Object Name)) {
  $bmp = New-Object System.Drawing.Bitmap($f.FullName)
  $w = $bmp.Width; $h = $bmp.Height
  # the cell is 60x48 (aspect 1.25). cover-crop a 1.78 source -> keep the centre 70% of width.
  $targetAspect = 60.0 / 48.0
  $cropW = [int][Math]::Round($h * $targetAspect)
  $cropX = [int][Math]::Round(($w - $cropW) / 2.0)
  # measure only rows in the top 25% (background above the subject) to avoid the figure
  $y0 = [int]($h * 0.02); $y1 = [int]($h * 0.22)
  function ColMean($bmp, [int]$xa, [int]$xb, [int]$y0, [int]$y1) {
    $s = 0.0; $n = 0
    for ($y = $y0; $y -lt $y1; $y += 2) { for ($x = $xa; $x -lt $xb; $x += 2) { $s += (Lum $bmp.GetPixel($x, $y)); $n++ } }
    if ($n -eq 0) { return 0.0 }
    return $s / $n
  }
  $edgeW = [int][Math]::Max(8, $cropW * 0.06)
  $lEdge = ColMean $bmp $cropX ($cropX + $edgeW) $y0 $y1
  $rEdge = ColMean $bmp ($cropX + $cropW - $edgeW) ($cropX + $cropW) $y0 $y1
  $mid = ColMean $bmp ($cropX + [int]($cropW * 0.42)) ($cropX + [int]($cropW * 0.58)) $y0 $y1
  $edge = ($lEdge + $rEdge) / 2.0
  $delta = $edge - $mid
  $verdict = if ([Math]::Abs($delta) -gt 4.0) { 'BAND ARTIFACT' } else { 'clean' }
  '{0,-24} {1,9:N1} {2,9:N1} {3,9:N1} {4,9}  {5}' -f $f.Name, $edge, $mid, $delta, ('x ' + $cropX + '..' + ($cropX + $cropW)), $verdict
  $bmp.Dispose()
}
'(edge-mid > 4 means the outer columns that survive the crop are brighter/darker than the backdrop:',
' a generated letterbox or frame artifact. It must be cropped further or the cell will show a seam.)'
