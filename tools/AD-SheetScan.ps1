# AD-SheetScan.ps1 - scan a sheet texture on a grid and report, per 60x48 window,
# colour count + edge density. Used to test the hypothesis "the art is on the sheet but
# the MappedImage coords point at the wrong offset" (a wiring bug, not an art bug).
# Pure ASCII, read-only.
param(
  [string]$Tex = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [int]$CellW = 60,
  [int]$CellH = 48,
  [int]$StepX = 1,
  [int]$StepY = 1,
  [string]$Out = 'mod\work\review-ring\AD-sheet-scan.tsv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$p = if ([IO.Path]::IsPathRooted($Tex)) { $Tex } else { Join-Path $root $Tex }
$b = [IO.File]::ReadAllBytes($p)
$w = [int]$b[12] + 256*[int]$b[13]
$h = [int]$b[14] + 256*[int]$b[15]
$d = [int]($b[16]/8)
$top = [bool]($b[17] -band 0x20)
$off = 18
if ($b[1] -ne 0) { $off += $b[0]*4 }
'{0}: {1}x{2} bpp={3} topdown={4}' -f (Split-Path $p -Leaf), $w, $h, ($d*8), $top

# luma plane, top-down
$lum = New-Object 'double[]' ($w*$h)
for ($y = 0; $y -lt $h; $y++) {
  $sy = if ($top) { $y } else { $h-1-$y }
  for ($x = 0; $x -lt $w; $x++) {
    $o = $off + (($sy*$w)+$x)*$d
    $lum[$y*$w+$x] = 0.299*$b[$o+2] + 0.587*$b[$o+1] + 0.114*$b[$o]
  }
}

$rows = @()
for ($cy = 0; $cy + $CellH -le $h; $cy += $StepY) {
  for ($cx = 0; $cx + $CellW -le $w; $cx += $StepX) {
    # edge density
    $es = 0.0; $ec = 0
    for ($y = $cy; $y -lt $cy+$CellH; $y++) {
      for ($x = $cx; $x -lt $cx+$CellW-1; $x++) {
        $es += [Math]::Abs($lum[$y*$w+$x+1] - $lum[$y*$w+$x]); $ec++
      }
      if ($y+1 -lt $h) {
        for ($x = $cx; $x -lt $cx+$CellW; $x++) {
          $es += [Math]::Abs($lum[($y+1)*$w+$x] - $lum[$y*$w+$x]); $ec++
        }
      }
    }
    $edge = if ($ec -gt 0) { $es/$ec } else { 0 }
    # colour count in window
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($y = $cy; $y -lt $cy+$CellH; $y++) {
      for ($x = $cx; $x -lt $cx+$CellW; $x++) {
        $sy = if ($top) { $y } else { $h-1-$y }
        $o = $off + (($sy*$w)+$x)*$d
        $k = ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o]
        [void]$set.Add($k)
      }
    }
    $rows += [pscustomobject]@{ CX=$cx; CY=$cy; Colours=$set.Count; Edge=[Math]::Round($edge,2) }
  }
}
$rows | Export-Csv -Path (Join-Path $root $Out) -NoTypeInformation -Encoding ASCII
$top10 = @($rows | Sort-Object Edge -Descending | Select-Object -First 12)
'--- highest edge density windows (likely real art) ---'
foreach ($r in $top10) { '  x={0,4} y={1,4}  colours={2,5}  edge={3}' -f $r.CX,$r.CY,$r.Colours,$r.Edge }
'--- lowest edge density windows (noise/flat) ---'
$bot = @($rows | Sort-Object Edge | Select-Object -First 4)
foreach ($r in $bot) { '  x={0,4} y={1,4}  colours={2,5}  edge={3}' -f $r.CX,$r.CY,$r.Colours,$r.Edge }
''
'TSV: {0}' -f $Out
