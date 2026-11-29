# A12f-PackWide.ps1 - paste the 69x48 UkrSSHideBomb cell (the one non-standard cameo rect)
$ErrorActionPreference = 'Stop'
$ini = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$sheet = 'mod\uk\Art\Textures\ukr_ui_cameos.tga'
# find the rect
$cur = $null; $rect = $null
foreach ($line in [IO.File]::ReadLines($ini)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n = $Matches[1]; tex = ''; l = 0; t = 0; r = 0; b = 0 } }
  elseif ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l = [int]$Matches[1]; $cur.t = [int]$Matches[2]; $cur.r = [int]$Matches[3]; $cur.b = [int]$Matches[4]
    }
    elseif ($line -match '^\s*End') { if ($cur.n -eq 'UkrSSHideBomb' -and $cur.tex -eq 'ukr_ui_cameos.tga') { $rect = $cur }; $cur = $null }
  }
}
if (-not $rect) { Write-Host 'rect not found'; exit 1 }
Write-Host ('UkrSSHideBomb rect: ' + $rect.l + ',' + $rect.t + ' -> ' + $rect.r + ',' + $rect.b + ' = ' + ($rect.r - $rect.l) + 'x' + ($rect.b - $rect.t))

function ReadTgaRgba([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256 * [int]$b[13]; $h = [int]$b[14] + 256 * [int]$b[15]
  $px = New-Object byte[] ($w * $h * 4)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4; $d = ($iy * $w + $x) * 4
      $px[$d] = $b[$o + 2]; $px[$d + 1] = $b[$o + 1]; $px[$d + 2] = $b[$o]; $px[$d + 3] = 255
    }
  }
  return @{ px = $px; w = $w; h = $h }
}
$sheetBuf = ReadTgaRgba $sheet
$cell = ReadTgaRgba 'mod\work\ui\render\stencil\UkrSSHideBomb_69.tga'
$rw = $rect.r - $rect.l; $rh = $rect.b - $rect.t
for ($y = 0; $y -lt $rh; $y++) {
  for ($x = 0; $x -lt $rw; $x++) {
    $s = ($y * $rw + $x) * 4
    $d = ((($rect.t + $y) * 512) + $rect.l + $x) * 4
    $sheetBuf.px[$d] = $cell.px[$s]; $sheetBuf.px[$d + 1] = $cell.px[$s + 1]; $sheetBuf.px[$d + 2] = $cell.px[$s + 2]; $sheetBuf.px[$d + 3] = 255
  }
}
# write back
$w = 512; $h = 512; $px = $sheetBuf.px
$hdr = New-Object byte[] 18
$hdr[2] = 2; $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
$hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte](($h -shr 8) -band 0xFF)
$hdr[16] = 32; $hdr[17] = 0x08
$outb = New-Object byte[] (18 + $w * $h * 4)
[Array]::Copy($hdr, $outb, 18)
for ($fy = 0; $fy -lt $h; $fy++) {
  $iy = $h - 1 - $fy
  for ($x = 0; $x -lt $w; $x++) {
    $s = ($iy * $w + $x) * 4; $d = 18 + ($fy * $w + $x) * 4
    $outb[$d] = $px[$s + 2]; $outb[$d + 1] = $px[$s + 1]; $outb[$d + 2] = $px[$s]; $outb[$d + 3] = 255
  }
}
[IO.File]::WriteAllBytes($sheet, $outb)
Write-Host 'UkrSSHideBomb pasted'
