# A12-AtlasMap.ps1 - map an entire cameo atlas on the grid its own MappedImage coords use, so we
# can see how many cells carry usable (bright, coloured) art versus near-black ones.
param(
  [Parameter(Mandatory=$true)][string]$Texture,
  [int]$CellW = 62, [int]$CellH = 50,
  [int]$XStart = 1, [int]$YStart = 1
)
$ErrorActionPreference = 'Stop'
function Read-Tga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = $b[16]; $desc = $b[17]
  $originTop = [bool]($desc -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += 256 * 4 }
  $div = [int]($bpp / 8)
  $px = New-Object 'int[]' ($w * $h)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $ty = if ($originTop) { $fy } else { $h - 1 - $fy }
    $base = $off + $fy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $o = $base + $x * $div
      $px[$ty * $w + $x] = (([int]$b[$o + 2]) -shl 16) -bor (([int]$b[$o + 1]) -shl 8) -bor ([int]$b[$o])
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}
$r = Read-Tga $Texture
"atlas: $(Split-Path $Texture -Leaf) $($r.W)x$($r.H)  cell ${CellW}x${CellH} from ($XStart,$YStart)"
$cols = [int][Math]::Floor(($r.W - $XStart) / $CellW)
$rows = [int][Math]::Floor(($r.H - $YStart) / $CellH)
"grid: $cols x $rows = $($cols*$rows) cells"
$usable = 0; $dark = 0; $empty = 0
for ($cy = 0; $cy -lt $rows; $cy++) {
  $line = ''
  for ($cx = 0; $cx -lt $cols; $cx++) {
    $x0 = $XStart + $cx * $CellW; $x1 = $x0 + $CellW - 2
    $y0 = $YStart + $cy * $CellH; $y1 = $y0 + $CellH - 2
    $lumS = 0.0; $n = 0; $satS = 0.0
    for ($y = $y0; $y -lt $y1; $y += 2) {
      for ($x = $x0; $x -lt $x1; $x += 2) {
        $q = $r.Px[$y * $r.W + $x]
        $rr = ($q -shr 16) -band 0xFF; $gg = ($q -shr 8) -band 0xFF; $bb = $q -band 0xFF
        $lumS += (0.299 * $rr + 0.587 * $gg + 0.114 * $bb)
        $mx = [Math]::Max($rr, [Math]::Max($gg, $bb)); $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
        if ($mx -gt 18) { $satS += (($mx - $mn) / [double]$mx) }
        $n++
      }
    }
    if ($n -eq 0) { continue }
    $lum = $lumS / $n; $sat = $satS / $n
    $mark = '.'
    if ($lum -lt 6) { $mark = ' '; $empty++ }
    elseif ($lum -lt 30) { $mark = 'x'; $dark++ }
    else { $mark = '#'; $usable++ }
    $line += $mark
  }
  "row $cy  |$line|"
}
''
"#=usable(bright)  x=near-black(dark)  (space)=empty"
"usable=$usable  dark=$dark  empty=$empty of $($cols*$rows)"
