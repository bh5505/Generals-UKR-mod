# ProbeAlpha.ps1 - report the alpha statistics of a TGA, and of each 60x48 cameo cell in it.
#
# WHY: "the icon boxes are there but blank, and still clickable" is the signature of alpha = 0. The
# engine draws nothing but the hit-test still works, so the button is functionally alive and visually
# empty. RGB being correct does not help: alpha 0 is invisible.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$CellW = 60,
  [int]$CellH = 48,
  [int]$PitchX = 62,
  [int]$PitchY = 50
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($Path)
$idLen = $b[0]; $cmap = $b[1]; $type = $b[2]
$w = [int]$b[12] + ([int]$b[13] -shl 8)
$h = [int]$b[14] + ([int]$b[15] -shl 8)
$bpp = $b[16]
$desc = $b[17]
$topDown = (($desc -band 0x20) -ne 0)
"$([System.IO.Path]::GetFileName($Path)) : ${w}x${h} type=$type bpp=$bpp desc=0x$('{0:X2}' -f $desc) topDown=$topDown"

if ($bpp -ne 32 -or $type -ne 2) { "  not an uncompressed 32bpp TGA - cannot analyse pixels"; exit 1 }
$dataStart = 18 + $idLen + $(if ($cmap) { [BitConverter]::ToUInt16($b, 7) * [int]($b[7] / 8) } else { 0 })
# simpler: standard 18-byte header for type 2 with no colour map
$dataStart = 18 + $idLen

function Px([int]$x, [int]$y) {
  $row = if ($topDown) { $y } else { $h - 1 - $y }
  $o = $dataStart + ($row * $w + $x) * 4
  if ($o + 3 -ge $b.Length) { return $null }
  return @($b[$o + 2], $b[$o + 1], $b[$o], $b[$o + 3])   # BGR(A) -> R,G,B,A
}

# whole-image alpha
$zero = 0; $full = 0; $mid = 0; $total = 0
for ($y = 0; $y -lt $h; $y += 2) {
  for ($x = 0; $x -lt $w; $x += 2) {
    $p = Px $x $y; if (-not $p) { continue }
    $total++
    if ($p[3] -eq 0) { $zero++ } elseif ($p[3] -eq 255) { $full++ } else { $mid++ }
  }
}
"  alpha over whole sheet: total=$total  zero=$zero  partial=$mid  opaque=$full"
if ($zero -eq $total) { "  >> ENTIRE IMAGE IS FULLY TRANSPARENT" }

# per-cell alpha, for the cells a build bar would use
$cols = [Math]::Floor(($w + 2) / $PitchX)
$rows = [Math]::Floor(($h + 2) / $PitchY)
"  grid: ${cols} x ${rows} cells of ${CellW}x${CellH} (pitch ${PitchX}x${PitchY})"
$blank = 0; $used = 0
for ($r = 0; $r -lt $rows; $r++) {
  for ($c = 0; $c -lt $cols; $c++) {
    $sum = 0; $n = 0; $rgb = 0
    for ($y = 0; $y -lt $CellH; $y += 4) {
      for ($x = 0; $x -lt $CellW; $x += 4) {
        $p = Px ($c * $PitchX + $x) ($r * $PitchY + $y)
        if (-not $p) { continue }
        $sum += $p[3]; $rgb += ($p[0] + $p[1] + $p[2]); $n++
      }
    }
    if ($n -eq 0) { continue }
    $meanA = [int]($sum / $n); $meanRGB = [int]($rgb / ($n * 3))
    $used++
    if ($meanA -lt 8) { $blank++; if ($blank -le 12) { "    cell r$r c$c : meanAlpha=$meanA meanRGB=$meanRGB  <<< BLANK" } }
  }
}
"  cells: $used   fully-blank (alpha<8): $blank"
