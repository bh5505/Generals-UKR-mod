# AD7-ascii.ps1 -- luminance map of one cell at native size, 1 char per NxN px block. Never prints an image.
# NOTE: PowerShell variables are CASE-INSENSITIVE. $R (Right) and $r (row) collide -- never use either.
param([string]$Root = 'C:\Users\libby\Default Project', [string]$Csv, [string]$Cell, [int]$Step = 2)
$ErrorActionPreference = 'Stop'
. (Join-Path $Root 'tools\DdsOps.ps1')
$texDir = Join-Path $Root 'mod\uk\Art\Textures'
$rows = Import-Csv $Csv
$hit = $rows | Where-Object { $_.Name -eq $Cell } | Select-Object -First 1
if (-not $hit) { "no such cell: $Cell"; exit 1 }

$ini = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$rectL = 0; $rectT = 0; $rectR = 0; $rectB = 0
$inside = $false
foreach ($ln in [System.IO.File]::ReadAllLines($ini)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $inside = ($matches[1] -eq $Cell); continue }
    if ($inside -and $ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $rectL = [int]$matches[1]; $rectT = [int]$matches[2]; $rectR = [int]$matches[3]; $rectB = [int]$matches[4]
    }
    if ($inside -and $ln -match '^\s*End\s*$') { break }
}

$path = Join-Path $texDir $hit.Tex
$bytes = [System.IO.File]::ReadAllBytes($path)
$imgW = [int]$bytes[12] + ([int]$bytes[13] -shl 8)
$imgH = [int]$bytes[14] + ([int]$bytes[15] -shl 8)
$t = ReadTga $path
$isTop = [bool]($bytes[17] -band 0x20)
if ($rectR -le 0 -and $rectB -le 0) { $rectL = 0; $rectT = 0; $rectR = $imgW; $rectB = $imgH }

"$Cell   $($hit.Tex)   rect $rectL,$rectT -> $rectR,$rectB   ($($rectR-$rectL)x$($rectB-$rectT))   lang $($hit.Lang)"
"origin: " + $(if ($isTop) { 'TOP-DOWN (desc 0x20)' } else { 'bottom-up (desc 0x08)' })
"legend: ' '=alpha<8  . <40  : <70  - <100  = <130  + <160  * <200  # >=200"
$ramp = @(' ', '.', ':', '-', '=', '+', '*', '#')
for ($yy = $rectT; $yy -lt $rectB; $yy += $Step) {
    $line = ''
    for ($xx = $rectL; $xx -lt $rectR; $xx += $Step) {
        $acc = 0.0; $cnt = 0
        for ($dy = 0; $dy -lt $Step; $dy++) {
            for ($dx = 0; $dx -lt $Step; $dx++) {
                if (($yy + $dy) -ge $rectB -or ($xx + $dx) -ge $rectR) { continue }
                $sy = if ($isTop) { $yy + $dy } else { $imgH - 1 - ($yy + $dy) }
                $v = $t.Px[$sy * $imgW + ($xx + $dx)]
                $a = ($v -shr 24) -band 0xFF
                if ($a -lt 8) { continue }
                $pr = ($v -shr 16) -band 0xFF; $pg = ($v -shr 8) -band 0xFF; $pb = $v -band 0xFF
                $acc += 0.299 * $pr + 0.587 * $pg + 0.114 * $pb; $cnt++
            }
        }
        if ($cnt -eq 0) { $line += ' '; continue }
        $lum = $acc / $cnt
        $i = if ($lum -lt 40) { 1 } elseif ($lum -lt 70) { 2 } elseif ($lum -lt 100) { 3 } elseif ($lum -lt 130) { 4 } elseif ($lum -lt 160) { 5 } elseif ($lum -lt 200) { 6 } else { 7 }
        $line += $ramp[$i]
    }
    $line
}
