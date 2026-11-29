# AD-blank-check.ps1 -- NATIVE-size sheet of the lowest-colour / lowest-edge cameos,
# i.e. the cells most likely to be the "coloured blob" the user complains about.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing

$texDir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'
$audit = Import-Csv (Join-Path $PSScriptRoot 'AD-final-audit.csv')

# pick the worst 12 by edge energy among VISIBLE 60x48 cameos
$cand = $audit | Where-Object { $_.Size -eq '60x48' -and $_.Visible -eq 'VISIBLE' } |
  Sort-Object { [double]$_.Edge } | Select-Object -First 12

$cellW = 64; $cellH = 52; $pad = 2; $cols = 4
$nrows = [int][Math]::Ceiling($cand.Count / [double]$cols)
$bmp = New-Object System.Drawing.Bitmap(($cols * ($cellW + $pad) + $pad), ($nrows * ($cellH + $pad) + $pad))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 30, 30, 34))

$cache = @{}
for ($i = 0; $i -lt $cand.Count; $i++) {
  $r = $cand[$i]
  $L = [int]$r.L; $T = [int]$r.T
  if (-not $cache.ContainsKey($r.Sheet)) { $cache[$r.Sheet] = ReadTga (Join-Path $texDir $r.Sheet) }
  $img = $cache[$r.Sheet]; $sw = $img.W; $px = $img.Px
  $cx = $pad + ($i % $cols) * ($cellW + $pad)
  $cy = $pad + [int][Math]::Floor($i / $cols) * ($cellH + $pad)
  for ($y = 0; $y -lt 48; $y++) {
    for ($x = 0; $x -lt 60; $x++) {
      $v = $px[($T + $y) * $sw + ($L + $x)]
      if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
      $bmp.SetPixel($cx + $x, $cy + $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
    }
  }
}
$out = Join-Path $PSScriptRoot 'AD-WORST12.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $out  (native 60x48)"
$i = 1
foreach ($r in $cand) { "  {0,2}. {1,-24} colours={2,-5} edge={3,-5}" -f $i, $r.Name, $r.Colours, $r.Edge; $i++ }
