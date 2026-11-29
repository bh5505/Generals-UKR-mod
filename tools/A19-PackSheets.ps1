# A19-PackSheets.ps1 - pack cropped cell PNGs into 512x512 TGA sheets and emit the
# MappedImage blocks. (The fragment generator is A19-Fragment.ps1 - it needs the live
# CommandButton/Object lines, which this tool does not touch.)
#
# Inputs:  mod\work\capture\cells\<id>_c060.png (60x48) and <id>_p120.png (120x96)
#          mod\work\capture\sheetmap.tsv  (id<TAB>image<TAB>class[cameo|portrait|both])
# Outputs: mod\work\capture\out\ukr_cap_cameos.tga          (62x50 pitch, 80 cells)
#          mod\work\capture\out\ukr_cap_portraits_a/b.tga   (122x98 pitch, 20 cells each)
#          mod\work\capture\out\UkraineCaptureMappedImages.ini
param([string]$CellsDir = 'mod\work\capture\cells', [string]$MapFile = 'mod\work\capture\sheetmap.tsv', [string]$OutDir = 'mod\work\capture\out')
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
Add-Type -AssemblyName System.Drawing
. (Join-Path $w 'tools\DdsOps.ps1')
New-Item -ItemType Directory -Force (Join-Path $w $OutDir) | Out-Null

function Save-SheetTga([System.Drawing.Bitmap]$bmp, [string]$path) {
  $rect = New-Object System.Drawing.Rectangle(0, 0, 512, 512)
  $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bytes = New-Object 'byte[]' (512 * 512 * 4)
  [System.Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
  $bmp.UnlockBits($data)
  $px = New-Object 'int[]' (512 * 512)
  for ($i = 0; $i -lt $px.Length; $i++) {
    $o = $i * 4
    # DdsOps WriteTga32 wants ARGB ints (A=24..31, R=16..23, G=8..15, B=0..7)
    $px[$i] = ([int]$bytes[$o + 3] -shl 24) -bor ([int]$bytes[$o + 2] -shl 16) -bor ([int]$bytes[$o + 1] -shl 8) -bor ([int]$bytes[$o])
  }
  WriteTga32 $path 512 512 $px | Out-Null
  return $path
}

function Build-Sheet([object[]]$items, [int]$cols, [int]$pitchX, [int]$pitchY, [int]$cellW, [int]$cellH, [string]$cellSuffix, [hashtable]$map, [string]$texName) {
  $sheet = New-Object System.Drawing.Bitmap(512, 512)
  $g = [System.Drawing.Graphics]::FromImage($sheet)
  $g.Clear([System.Drawing.Color]::FromArgb(255, 0, 0, 0))
  $idx = 0
  foreach ($r in $items) {
    $col = $idx % $cols; $row = [Math]::Floor($idx / $cols)
    $x0 = 1 + $col * $pitchX; $y0 = 1 + $row * $pitchY
    $p = Join-Path $w ($CellsDir + '\' + $r.id + $cellSuffix)
    if (-not (Test-Path $p)) { Write-Host ("MISSING cell {0}" -f $p); $idx++; continue }
    $cell = [System.Drawing.Bitmap]::FromFile($p)
    $g.DrawImage($cell, (New-Object System.Drawing.Rectangle($x0, $y0, $cellW, $cellH)), (New-Object System.Drawing.Rectangle(0, 0, $cellW, $cellH)), [System.Drawing.GraphicsUnit]::Pixel)
    $cell.Dispose()
    $imgName = $r.image
    if ($cellSuffix -eq '_p120.png') { $imgName = $r.image + '_P' }
    $map[$imgName] = @{ x = $x0; y = $y0; tex = $texName }
    $idx++
  }
  $g.Dispose()
  return $sheet
}

$rows = New-Object System.Collections.ArrayList
$mapLines = [System.IO.File]::ReadAllLines((Join-Path $w $MapFile))
$mapHdr = ($mapLines[0] -split "`t")
for ($mi = 1; $mi -lt $mapLines.Count; $mi++) {
  $mc = $mapLines[$mi] -split "`t"
  if ($mc.Count -lt 3) { continue }
  $mrow = @{}
  for ($ci = 0; $ci -lt $mapHdr.Count -and $ci -lt $mc.Count; $ci++) { $mrow[$mapHdr[$ci]] = $mc[$ci] }
  [void]$rows.Add($mrow)
}

# ---- cameo sheet
$cameoMap = @{}
$cameoItems = @($rows | Where-Object { $_.class -match 'cameo|both' })
if ($cameoItems.Count -gt 80) { throw "cameo cells $($cameoItems.Count) > 80" }
$sheetC = Build-Sheet $cameoItems 8 62 50 60 48 '_c060.png' $cameoMap 'ukr_cap_cameos.tga'
Save-SheetTga $sheetC (Join-Path $w ($OutDir + '\ukr_cap_cameos.tga')) | Out-Null
$sheetC.Dispose()

# ---- portrait sheets (20 cells each)
$portraitMap = @{}
$portItems = @($rows | Where-Object { $_.class -match 'portrait|both' })
$batchA = @($portItems | Select-Object -First 20)
$batchB = @($portItems | Select-Object -Skip 20 -First 20)
if ($portItems.Count -gt 40) { throw "portrait cells $($portItems.Count) > 40" }
$sheetA = Build-Sheet $batchA 4 122 98 120 96 '_p120.png' $portraitMap 'ukr_cap_portraits_a.tga'
Save-SheetTga $sheetA (Join-Path $w ($OutDir + '\ukr_cap_portraits_a.tga')) | Out-Null
$sheetA.Dispose()
$sheetB = Build-Sheet $batchB 4 122 98 120 96 '_p120.png' $portraitMap 'ukr_cap_portraits_b.tga'
Save-SheetTga $sheetB (Join-Path $w ($OutDir + '\ukr_cap_portraits_b.tga')) | Out-Null
$sheetB.Dispose()

# ---- MappedImage blocks
$sb = New-Object System.Text.StringBuilder
foreach ($k in $cameoMap.Keys) {
  $c = $cameoMap[$k]
  [void]$sb.AppendLine("MappedImage $k")
  [void]$sb.AppendLine("  Texture = ukr_cap_cameos.tga")
  [void]$sb.AppendLine("  TextureWidth = 512")
  [void]$sb.AppendLine("  TextureHeight = 512")
  [void]$sb.AppendLine(("  Coords = Left:{0} Top:{1} Right:{2} Bottom:{3}" -f $c.x, $c.y, ($c.x + 60), ($c.y + 48)))
  [void]$sb.AppendLine("  Status = NONE")
  [void]$sb.AppendLine("End")
  [void]$sb.AppendLine("")
}
foreach ($k in $portraitMap.Keys) {
  $c = $portraitMap[$k]
  [void]$sb.AppendLine("MappedImage $k")
  [void]$sb.AppendLine(("  Texture = {0}" -f $c.tex))
  [void]$sb.AppendLine("  TextureWidth = 512")
  [void]$sb.AppendLine("  TextureHeight = 512")
  [void]$sb.AppendLine(("  Coords = Left:{0} Top:{1} Right:{2} Bottom:{3}" -f $c.x, $c.y, ($c.x + 120), ($c.y + 96)))
  [void]$sb.AppendLine("  Status = NONE")
  [void]$sb.AppendLine("End")
  [void]$sb.AppendLine("")
}
[System.IO.File]::WriteAllText((Join-Path $w ($OutDir + '\UkraineCaptureMappedImages.ini')), $sb.ToString(), [System.Text.Encoding]::ASCII)
"cameo cells: {0}  portrait cells: {1}" -f $cameoMap.Count, $portraitMap.Count
