# AD7-hazards.ps1 -- the four defect classes no gate covers. For each: does it REACH A PLAYER,
# or is it only a tooling hazard? Measured, not asserted.
param([string]$Root = 'C:\Users\libby\Default Project')
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'

'=== H1. TGA DESC BIT / BPP INVENTORY across the UI sheets ==='
'  project convention: 32bpp, desc 0x08 (bottom-up). Atlases are 0x20 (top-down).'
'{0,-30} {1,11} {2,5} {3,7} {4,10}' -f 'file','size','bpp','desc','note'
Get-ChildItem $texDir -Filter 'ukr_ui_*.tga' | Sort-Object Name | ForEach-Object {
    $b = [System.IO.File]::ReadAllBytes($_.FullName)
    $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
    $note = ''
    if ($b[16] -eq 24) { $note += '24bpp(no alpha) ' }
    if (($b[17] -band 0x20) -ne 0) { $note += 'top-down' } else { $note += 'bottom-up' }
    '{0,-30} {1,11} {2,5} {3,7} {4,10}' -f $_.Name, "${w}x${h}", $b[16], ('0x{0:X2}' -f $b[17]), $note
}
Get-ChildItem $texDir -Filter 'ukr_cb_*.tga' | Sort-Object Name | ForEach-Object {
    $b = [System.IO.File]::ReadAllBytes($_.FullName)
    $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
    $note = ''
    if ($b[16] -eq 24) { $note += '24bpp(no alpha) ' }
    if (($b[17] -band 0x20) -ne 0) { $note += 'top-down' } else { $note += 'bottom-up' }
    '{0,-30} {1,11} {2,5} {3,7} {4,10}' -f $_.Name, "${w}x${h}", $b[16], ('0x{0:X2}' -f $b[17]), $note
}

''
'=== H2. THE 64x64 GENERAL FRAMES: is there a letterbox? ==='
foreach ($n in @('ZelenskyPortrait.tga','ZelenskyPortrait_48.tga','HromPortrait_48.tga','MelnykPortrait_48.tga')) {
    $p = Join-Path $texDir $n
    if (-not (Test-Path $p)) { continue }
    $b = [System.IO.File]::ReadAllBytes($p)
    $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
    $im = ReadTga $p
    $isTop = [bool]($b[17] -band 0x20)
    # count rows/cols that are entirely transparent
    $emptyRow = 0; $emptyCol = 0
    for ($y = 0; $y -lt $h; $y++) {
        $sy = if ($isTop) { $y } else { $h - 1 - $y }
        $all = $true
        for ($x = 0; $x -lt $w; $x++) { if (((($im.Px[$sy * $w + $x]) -shr 24) -band 0xFF) -gt 8) { $all = $false; break } }
        if ($all) { $emptyRow++ }
    }
    for ($x = 0; $x -lt $w; $x++) {
        $all = $true
        for ($y = 0; $y -lt $h; $y++) {
            $sy = if ($isTop) { $y } else { $h - 1 - $y }
            if (((($im.Px[$sy * $w + $x]) -shr 24) -band 0xFF) -gt 8) { $all = $false; break }
        }
        if ($all) { $emptyCol++ }
    }
    # opaque bbox
    $minX = $w; $maxX = -1; $minY = $h; $maxY = -1
    for ($y = 0; $y -lt $h; $y++) {
        $sy = if ($isTop) { $y } else { $h - 1 - $y }
        for ($x = 0; $x -lt $w; $x++) {
            if (((($im.Px[$sy * $w + $x]) -shr 24) -band 0xFF) -gt 8) {
                if ($x -lt $minX) { $minX = $x }; if ($x -gt $maxX) { $maxX = $x }
                if ($y -lt $minY) { $minY = $y }; if ($y -gt $maxY) { $maxY = $y }
            }
        }
    }
    $bw = if ($maxX -ge 0) { $maxX - $minX + 1 } else { 0 }
    $bh = if ($maxY -ge 0) { $maxY - $minY + 1 } else { 0 }
    '{0,-24} {1}x{2}  opaque bbox {3}x{4} at ({5},{6})  emptyRows {7} emptyCols {8}' -f $n, $w, $h, $bw, $bh, $minX, $minY, $emptyRow, $emptyCol
}

''
'=== H3. WHICH OF THESE DOES THE ENGINE ACTUALLY SAMPLE? (refs from MappedImage) ==='
$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$txt = [System.IO.File]::ReadAllText($ini)
foreach ($n in @('ukr_ui_flagwm.tga','ukr_ui_watermark.tga','ukr_ui_gameinfo.tga','ZelenskyPortrait.tga','ZelenskyPortrait_48.tga','HromPortrait_48.tga','MelnykPortrait_48.tga')) {
    $c = ([regex]::Matches($txt, [regex]::Escape($n))).Count
    $orbits = if ($c -gt 0) { "referenced by $c MappedImage block(s)" } else { 'ORPHAN - nothing samples it' }
    '{0,-28} {1}' -f $n, $orbits
}
