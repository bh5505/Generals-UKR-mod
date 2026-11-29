# A19-CellProbe.ps1 - verify candidate control-bar button rects on a capture.
# For each candidate cell, print mean luminance, saturation, distinct colours and
# edge energy - a populated button plate differs clearly from an empty plate.
param(
  [Parameter(Mandatory=$true)][string]$Path,
  [int]$OriginX = 0, [int]$OriginY = 548,
  [int]$CellW = 56, [int]$CellH = 21,
  [string]$Cells = '1:0,2:0,3:0,4:0,5:0,6:0,7:1,8:1,9:1,10:1,11:1,12:1'
)
# cells syntax: <slot>:<rowIndex 0=top,1=bottom>,... ; column = ((slot-1) mod 6)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$img = [System.Drawing.Bitmap]::FromFile($Path)
foreach ($tok in ($Cells -split ',')) {
  $kv = $tok -split ':'
  $slot = [int]$kv[0]; $row = [int]$kv[1]
  $col = [int](($slot - 1) % 6)
  $x0 = $OriginX + $col * 60 + 4
  $y0 = $OriginY + $row * 25 + 3
  $x1 = $x0 + $CellW - 8
  $y1 = $y0 + $CellH - 6
  $lum = 0.0; $n = 0; $edge = 0.0
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $p = $img.GetPixel($x, $y)
      $l = 0.299*$p.R + 0.587*$p.G + 0.114*$p.B
      $lum += $l; $n++
      [void]$set.Add(($p.R -shr 3) -shl 10 -bor ($p.G -shr 3) -shl 5 -bor ($p.B -shr 3))
      if ($x -lt ($x1 - 1)) {
        $q = $img.GetPixel($x+1, $y)
        $l2 = 0.299*$q.R + 0.587*$q.G + 0.114*$q.B
        $edge += [Math]::Abs($l - $l2)
      }
    }
  }
  if ($n -eq 0) { 'slot {0,2}: EMPTY' -f $slot; continue }
  $lum = $lum / $n; $edge = $edge / $n
  'slot {0,2}: cell ({1},{2})..({3},{4}) lum={5,6:N1} edge={6,5:N2} colours={7}' -f $slot, $x0, $y0, $x1, $y1, $lum, $edge, $set.Count
}
$img.Dispose()
