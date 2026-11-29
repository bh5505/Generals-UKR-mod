# AD8-HeadCheck.ps1 - is the FACE fully inside the plate, and framed like the approved set?
#
# WHY: provenance proves which photo, framing proves the crop. Neither is enough on its own.
# A crop can be a faithful derivative of the real photograph and still cut the crown off, and at
# 48 px in the faction picker a decapitated general is the entire read. The orchestrator's own
# standard is "crop and grade only; no stylisation" - so the only framing question is whether the
# subject survived the crop.
#
# Method: skin-tone mask (the one thing a portrait cannot fake), then report its bounding box as
# fractions of the plate, plus how many mask pixels touch each edge. A face touching the TOP edge is
# a cropped crown; a face with clearance on all sides is intact.
#
# Reported against Hrom and Melnyk (user-approved in-game) so "framed like the set" is measured.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent

function Read-Tga32([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j + 3], [int]$b[$j + 2], [int]$b[$j + 1], [int]$b[$j]))
    }
  }
  return $bmp
}

# skin mask: wide enough for lit/dark skin, strict enough to reject the charcoal plate
function IsSkin([int]$r, [int]$g, [int]$bl) {
  if ($r -lt 55) { return $false }
  if (-not ($r -ge $g -and $g -ge $bl)) { return $false }
  $mx = [Math]::Max($r, [Math]::Max($g, $bl)); $mn = [Math]::Min($r, [Math]::Min($g, $bl))
  if ($mx -le 0) { return $false }
  $sat = ($mx - $mn) / [double]$mx
  if ($sat -lt 0.10 -or $sat -gt 0.72) { return $false }
  $d = $r - $bl
  if ($d -lt 12 -or $d -gt 150) { return $false }
  return $true
}

function HeadStats([string]$path, [int]$art) {
  $bmp = Read-Tga32 $path
  $x0 = $art; $x1 = -1; $y0 = $art; $y1 = -1
  $cnt = 0
  $edgeT = 0; $edgeL = 0; $edgeR = 0; $edgeB = 0
  $rowHist = New-Object 'int[]' $art
  for ($y = 0; $y -lt $art; $y++) {
    for ($x = 0; $x -lt $art; $x++) {
      $c = $bmp.GetPixel($x, $y)
      if (IsSkin $c.R $c.G $c.B) {
        $cnt++; $rowHist[$y]++
        if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }
        if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y }
        if ($y -le 2) { $edgeT++ }
        if ($x -le 2) { $edgeL++ }
        if ($x -ge ($art - 3)) { $edgeR++ }
        if ($y -ge ($art - 3)) { $edgeB++ }
      }
    }
  }
  $bmp.Dispose()
  if ($cnt -eq 0) { return @{ Count = 0 } }
  # the WIDEST skin row is the face/jaw band; its height locates the face
  $best = 0; $bestY = 0
  for ($y = 0; $y -lt $art; $y++) { if ($rowHist[$y] -gt $best) { $best = $rowHist[$y]; $bestY = $y } }
  return @{
    Count = $cnt
    X0 = $x0 / [double]$art; X1 = $x1 / [double]$art
    Y0 = $y0 / [double]$art; Y1 = $y1 / [double]$art
    FaceBand = $bestY / [double]$art
    EdgeTop = $edgeT; EdgeLeft = $edgeL; EdgeRight = $edgeR; EdgeBottom = $edgeB
    CoverPct = 100.0 * $cnt / ($art * $art)
  }
}

$targets = @(
  @{ n = 'Hrom_192    (APPROVED)'; p = 'mod\uk\Art\Textures\HromPortrait_192.tga'; a = 192 },
  @{ n = 'Hrom_48     (APPROVED)'; p = 'mod\uk\Art\Textures\HromPortrait_48.tga'; a = 48 },
  @{ n = 'Melnyk_192  (APPROVED)'; p = 'mod\uk\Art\Textures\MelnykPortrait_192.tga'; a = 192 },
  @{ n = 'Melnyk_48   (APPROVED)'; p = 'mod\uk\Art\Textures\MelnykPortrait_48.tga'; a = 48 },
  @{ n = 'Zel SHIPPED _192'; p = 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga'; a = 192 },
  @{ n = 'Zel SHIPPED _48';  p = 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga'; a = 48 },
  @{ n = 'Zel AD8-final _192'; p = 'mod\work\round6\AD8-final\ZelenskyPortrait_192.tga'; a = 192 },
  @{ n = 'Zel AD8-final _48';  p = 'mod\work\round6\AD8-final\ZelenskyPortrait_48.tga'; a = 48 }
)

'{0,-24} {1,5} {2,6} {3,6} {4,6} {5,6} {6,7} {7,6} {8,5} {9,5} {10,5} {11,5}' -f 'portrait', 'skin%', 'x0', 'x1', 'y0', 'y1', 'faceY', 'cover', 'eTop', 'eLft', 'eRgt', 'eBot'
foreach ($t in $targets) {
  $full = Join-Path $root $t.p
  if (-not (Test-Path $full)) { '{0,-24} MISSING' -f $t.n; continue }
  $s = HeadStats $full $t.a
  if ($s.Count -eq 0) { '{0,-24}  no skin detected' -f $t.n; continue }
  '{0,-24} {1,5:N1} {2,6:N2} {3,6:N2} {4,6:N2} {5,6:N2} {6,7:N2} {7,6:N0} {8,5} {9,5} {10,5} {11,5}' -f `
    $t.n, $s.CoverPct, $s.X0, $s.X1, $s.Y0, $s.Y1, $s.FaceBand, $s.Count, $s.EdgeTop, $s.EdgeLeft, $s.EdgeRight, $s.EdgeBottom
}
''
'eTop > 0 means skin pixels sit on the top edge - the crown has been cropped.'
'y1 close to 1.00 means the face runs into the bottom edge - the chin/shoulders are cropped.'
