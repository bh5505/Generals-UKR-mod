# ProbeCellContent.ps1 - for each declared rect, where does the painted content ACTUALLY start and
# end vertically? Decisive replacement for guessing at offsets.
#
# A cell is painted edge-to-edge (full-bleed), so within its declared rect every row should be
# painted. If the first N rows of a rect are the uniform sheet fill, the rect is offset.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [string]$Fragment = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [int]$CellW = 120, [int]$CellH = 96
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$img = ReadTga $Sheet

# uniform-fill test: a row is "fill" if every sampled pixel equals the sheet's own fill colour
$fill = $img.Px[0]
"sheet fill at (0,0) = R{0} G{1} B{2} A{3}" -f (($fill -shr 16) -band 0xFF), (($fill -shr 8) -band 0xFF), ($fill -band 0xFF), (($fill -shr 24) -band 0xFF)
''
$lines = [System.IO.File]::ReadAllLines($Fragment)
$ent = @(); $cur = $null; $co = $null; $obj = $null; $pend = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*;\s*(\S+)\s+<-\s+was\s+') { $pend = $matches[1] }
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $co = $null; $obj = $pend }
  if ($lines[$i] -match '^\s*Coords\s*=\s*(.+)') { $co = $matches[1] }
  if ($lines[$i] -match '^\s*End\s*$' -and $cur) {
    $n = @([regex]::Matches($co, '-?\d+') | ForEach-Object { [int]$_.Value })
    $ent += [pscustomobject]@{ Name = $cur; L = $n[0]; T = $n[1]; R = $n[2]; B = $n[3] }
    $cur = $null
  }
}
'{0,-28} {1,4} {2,4} {3,7} {4,7} {5,7}' -f 'portrait','T','L','fillTop','fillBot','firstPaint'
$bad = 0
foreach ($e in $ent) {
  $ft = 0; $fb = 0
  # leading fill rows
  for ($y = 0; $y -lt $CellH; $y++) {
    $isFill = $true
    for ($x = 0; $x -lt $CellW; $x += 8) {
      $c = $img.Px[($e.T + $y) * $img.W + ($e.L + $x)]
      if ($c -ne $fill) { $isFill = $false; break }
    }
    if ($isFill) { $ft++ } else { break }
  }
  for ($y = $CellH - 1; $y -ge 0; $y--) {
    $isFill = $true
    for ($x = 0; $x -lt $CellW; $x += 8) {
      $c = $img.Px[($e.T + $y) * $img.W + ($e.L + $x)]
      if ($c -ne $fill) { $isFill = $false; break }
    }
    if ($isFill) { $fb++ } else { break }
  }
  if ($ft -gt 0 -or $fb -gt 0) { $bad++ }
  '{0,-28} {1,4} {2,4} {3,7} {4,7} {5,7}' -f ($e.Name -replace 'UkrPortrait_',''), $e.T, $e.L, $ft, $fb, 'ok' 
}
''
"rects with unpainted edge rows : $bad of $($ent.Count)"
'EXPECT 0 and 0 for every rect: the cells are full-bleed, so a declared rect must contain no fill.'
