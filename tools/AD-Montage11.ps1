# AD-Montage11.ps1 - the accepted 11 at NATIVE size, one row per family, on a neutral card.
# Distinct filename from the round6 working set so a parallel agent cannot clobber it.
# Flat data model on purpose: this build's PS 5.1 corrupts nested @() element lists silently.
param(
  [string]$OutFile = ''
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
if (-not $OutFile) { $OutFile = Join-Path $root 'mod\work\review-ring\AD-ROUND6-ACCEPTED-11.png' }

function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j]))
    }
  }
  return $bmp
}

$tex = Join-Path $root 'mod\uk\Art\Textures'

$cells = New-Object 'System.Collections.Generic.List[object]'
function AddCell([int]$row, [string]$file, [int]$w, [int]$h, [string]$label) {
  $o = [pscustomobject]@{ Row = $row; File = $file; W = $w; H = $h; Label = $label }
  $script:cells.Add($o)
}
AddCell 0 'ZelenskyPortrait_192.tga'      192 192 'Zelenskyy PHOTO'
AddCell 0 'HromPortrait_192.tga'          192 192 'Hrom archetype'
AddCell 0 'MelnykPortrait_192.tga'        192 192 'Melnyk archetype'
AddCell 1 'ukr_port_t64.tga'              120 96  'T-64'
AddCell 1 'ukr_port_t72.tga'              120 96  'T-72 cage'
AddCell 1 'ukr_port_abrams.tga'           120 96  'M1 Abrams'
AddCell 1 'ukr_port_trophy.tga'           120 96  'Trophy'
AddCell 2 'ukr_port_cmdcenter.tga'        120 96  'CmdPost'
AddCell 2 'ukr_port_officershouse.tga'    120 96  'Officers'
AddCell 2 'ukr_port_shtab.tga'            120 96  'Shtab'
AddCell 2 'ukr_port_ccrear.tga'           120 96  'cc_P rear'

$titles = @('ROW 1  three generals (faction select) 192x192', 'ROW 2  four tanks, four silhouettes 120x96', 'ROW 3  four buildings 120x96')

$gap = 10; $titleH = 15; $labelH = 12; $margin = 8
$nRows = 3

# width: widest row
$W = 0
for ($r = 0; $r -lt $nRows; $r++) {
  $s = $gap
  for ($i = 0; $i -lt $cells.Count; $i++) { if ($cells[$i].Row -eq $r) { $s += $cells[$i].W + $gap } }
  if ($s -gt $W) { $W = $s }
}
$W += $margin * 2

$H = $margin
for ($r = 0; $r -lt $nRows; $r++) {
  $tall = 0
  for ($i = 0; $i -lt $cells.Count; $i++) { if ($cells[$i].Row -eq $r -and $cells[$i].H -gt $tall) { $tall = $cells[$i].H } }
  $H += $titleH + $tall + $labelH + $gap
}
$H += $margin

"canvas ${W}x${H}, {0} cells" -f $cells.Count

$card = New-Object System.Drawing.Bitmap($W, $H)
$g = [System.Drawing.Graphics]::FromImage($card)
$g.Clear([System.Drawing.Color]::FromArgb(255, 26, 26, 30))
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit
$fTitle = New-Object System.Drawing.Font('Consolas', 10)
$fLabel = New-Object System.Drawing.Font('Consolas', 8)
$brTitle = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 255, 215, 0))
$brLabel = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 205, 205, 210))

$y = $margin
for ($r = 0; $r -lt $nRows; $r++) {
  $g.DrawString($titles[$r], $fTitle, $brTitle, [single]$margin, [single]$y)
  $y += $titleH
  $tall = 0
  for ($i = 0; $i -lt $cells.Count; $i++) { if ($cells[$i].Row -eq $r -and $cells[$i].H -gt $tall) { $tall = $cells[$i].H } }
  $x = $margin + $gap
  for ($i = 0; $i -lt $cells.Count; $i++) {
    if ($cells[$i].Row -ne $r) { continue }
    $c = $cells[$i]
    $p = Join-Path $tex $c.File
    if (-not (Test-Path $p)) { "  MISSING $($c.File)"; $x += $c.W + $gap; continue }
    $src = ReadTgaTopDown $p
    $dstRect = New-Object System.Drawing.Rectangle($x, $y, $c.W, $c.H)
    $srcRect = New-Object System.Drawing.Rectangle(0, 0, $c.W, $c.H)
    $g.DrawImage($src, $dstRect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
    $src.Dispose()
    $g.DrawString($c.Label, $fLabel, $brLabel, [single]$x, [single]($y + $c.H + 1))
    $x += $c.W + $gap
  }
  $y += $tall + $labelH + $gap
}
$g.Dispose()

New-Item -ItemType Directory -Force (Split-Path $OutFile -Parent) | Out-Null
$card.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$bytes = (Get-Item $OutFile).Length
"wrote $OutFile  ${W}x${H}  $bytes B  (native size, 1 source px = 1 card px)"
$card.Dispose()
