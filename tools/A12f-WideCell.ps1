# A12f-WideCell.ps1 - UkrSSHideBomb is the one 69x48 cell on the cameo sheet (documented).
# Draw it on a 69x48 canvas: the 120x96 design box is letterboxed so it stays consistent.
$ErrorActionPreference = 'Stop'
. 'tools\StencilIcons-More.ps1'
$cw = 69; $ch = 48
$bmp = New-Object System.Drawing.Bitmap -ArgumentList ($cw * 4), ($ch * 4)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.Clear((C (Pal 'bg')))
$g.ScaleTransform(4, 4)
# map the 120x96 design box into 69x48: scale = 48/96, offset x centred
$s = 48.0 / 96.0
$ox = (69 - 120 * $s) / 2.0
$g.TranslateTransform([float]$ox, 0)
$g.ScaleTransform([float]$s, [float]$s)
$cv = @{ bmp = $bmp; g = $g; w = 120; h = 96; ss = 4 }
Set-StencilFrame $cv
Draw-HideBomb $cv
$g.Dispose()
$buf = Get-StencilBuffer @{ bmp = $bmp; g = $null; w = $cw; h = $ch; ss = 4 }
$bmp.Dispose()
$cell = Resize-Rgba $buf $cw $ch
Write-Tga32 'mod\work\ui\render\stencil\UkrSSHideBomb_69.tga' $cell
Write-Host ('UkrSSHideBomb_69.tga -> ' + $cell.w + 'x' + $cell.h)
