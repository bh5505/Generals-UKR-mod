# AD-rank-sheet.ps1 -- best and worst cameo groups at NATIVE size, side by side.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing
$texDir = Join-Path $PSScriptRoot '..\..\uk\Art\Textures'
$audit = Import-Csv (Join-Path $PSScriptRoot 'AD-final-audit.csv')

$cameos = $audit | Where-Object { $_.Size -eq '60x48' }
$best = $cameos | Sort-Object { [double]$_.Edge } -Descending | Select-Object -First 8
$worst = $cameos | Sort-Object { [double]$_.Edge } | Select-Object -First 8

$cellW = 64; $cellH = 52; $pad = 2
$bmp = New-Object System.Drawing.Bitmap((8 * ($cellW + $pad) + $pad), (2 * ($cellH + $pad) + $pad))
$gr = [System.Drawing.Graphics]::FromImage($bmp)
$gr.Clear([System.Drawing.Color]::FromArgb(255, 28, 28, 32))
$cache = @{}
foreach ($row in @(@($best, 0), @($worst, 1))) {
  $set = $row[0]; $ry = [int]$row[1]
  for ($i = 0; $i -lt $set.Count; $i++) {
    $r = $set[$i]
    $L = [int]$r.L; $T = [int]$r.T
    if (-not $cache.ContainsKey($r.Sheet)) { $cache[$r.Sheet] = ReadTga (Join-Path $texDir $r.Sheet) }
    $img = $cache[$r.Sheet]; $sw = $img.W; $px = $img.Px
    $cx = $pad + $i * ($cellW + $pad); $cy = $pad + $ry * ($cellH + $pad)
    for ($y = 0; $y -lt 48; $y++) {
      for ($x = 0; $x -lt 60; $x++) {
        $v = $px[($T + $y) * $sw + ($L + $x)]
        if ((($v -shr 24) -band 0xFF) -lt 8) { continue }
        $bmp.SetPixel($cx + $x, $cy + $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
      }
    }
  }
}
$out = Join-Path $PSScriptRoot 'AD-RANK-NATIVE.png'
$bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)
$gr.Dispose(); $bmp.Dispose()
"wrote $out  (row 0 = best 8 by edge energy, row 1 = worst 8)"
"BEST:";  $i=1; foreach ($r in $best)  { "  {0}. {1,-24} edge={2}" -f $i, $r.Name, $r.Edge; $i++ }
"WORST:"; $i=1; foreach ($r in $worst) { "  {0}. {1,-24} edge={2}" -f $i, $r.Name, $r.Edge; $i++ }
