# AD-GridScan.ps1 - fast grid scan of a sheet: for every cell rect in a pitch grid,
# report mean luma, luma sd, edge density and distinct colour count.
# Distinguishes REAL ART (high sd + high edge + many colours) from the EMPTY BACKDROP
# field (low sd + low edge + few colours), which is what a MappedImage that points at
# an unpopulated part of a sheet actually renders.
# Pure ASCII, read-only.
param(
  [string]$Tex   = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [int]$CellW = 60,
  [int]$CellH = 48,
  [int]$OriginX = 1,
  [int]$OriginY = 1,
  [int]$PitchX  = 62,
  [int]$PitchY  = 50,
  [int]$Cols    = 8,
  [int]$Rows    = 4,
  [string]$Out  = 'mod\work\review-ring\AD-grid-scan.tsv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$p = if ([IO.Path]::IsPathRooted($Tex)) { $Tex } else { Join-Path $root $Tex }
$b = [IO.File]::ReadAllBytes($p)
$w = [int]$b[12] + 256*[int]$b[13]
$h = [int]$b[14] + 256*[int]$b[15]
$dd = [int]($b[16]/8)
$top = [bool]($b[17] -band 0x20)
$off = 18
if ($b[1] -ne 0) { $off += $b[0]*4 }

# one pass: build top-down luma + packed rgb planes
$lum = New-Object 'double[]' ($w * $h)
$rgb = New-Object 'int[]' ($w * $h)
for ($yy = 0; $yy -lt $h; $yy++) {
  $sy = if ($top) { $yy } else { $h - 1 - $yy }
  $base = $off + ($sy * $w) * $dd
  for ($xx = 0; $xx -lt $w; $xx++) {
    $o = $base + $xx * $dd
    $r = $b[$o+2]; $g = $b[$o+1]; $bl = $b[$o]
    $i = $yy * $w + $xx
    $lum[$i] = 0.299*$r + 0.587*$g + 0.114*$bl
    $rgb[$i] = (([int]$r -shl 16) -bor ([int]$g -shl 8) -bor [int]$bl)
  }
}

$outRows = @()
for ($ry = 0; $ry -lt $Rows; $ry++) {
  for ($rx = 0; $rx -lt $Cols; $rx++) {
    $ox = $OriginX + $rx * $PitchX
    $oy = $OriginY + $ry * $PitchY
    if ($ox + $CellW -gt $w -or $oy + $CellH -gt $h) { continue }
    $s = 0.0; $s2 = 0.0; $nn = 0
    $es = 0.0; $ec = 0
    $set = New-Object 'System.Collections.Generic.HashSet[int]'
    for ($yy = $oy; $yy -lt $oy + $CellH; $yy++) {
      for ($xx = $ox; $xx -lt $ox + $CellW; $xx++) {
        $i = $yy * $w + $xx
        $l = $lum[$i]
        $s += $l; $s2 += $l*$l; $nn++
        [void]$set.Add($rgb[$i])
        if ($xx + 1 -lt $ox + $CellW) { $es += [Math]::Abs($lum[$i+1] - $l); $ec++ }
        if ($yy + 1 -lt $oy + $CellH) { $es += [Math]::Abs($lum[$i+$w] - $l); $ec++ }
      }
    }
    $mean = $s/$nn
    $sd = [Math]::Sqrt([Math]::Max(0, ($s2/$nn) - $mean*$mean))
    $edge = if ($ec -gt 0) { $es/$ec } else { 0 }
    $outRows += [pscustomobject]@{
      Row=$ry; Col=$rx; X=$ox; Y=$oy
      Colours=$set.Count
      MeanLum=[Math]::Round($mean,1)
      Sd=[Math]::Round($sd,1)
      Edge=[Math]::Round($edge,2)
      Verdict=if ($sd -ge 14 -and $edge -ge 2.0) { 'ART' } else { 'EMPTY' }
    }
  }
}
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if ($od -and -not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$outRows | Export-Csv -Path $outFull -NoTypeInformation -Encoding ASCII

'=== {0} grid scan ({1}x{2} cells, origin {3},{4} pitch {5},{6}) ===' -f `
  (Split-Path $p -Leaf), $CellW, $CellH, $OriginX, $OriginY, $PitchX, $PitchY
'  thresh: sd>=14 AND edge>=2.0 -> ART'
''
'     '
foreach ($ry in 0..($Rows-1)) {
  $line = '  r{0} ' -f $ry
  foreach ($rx in 0..($Cols-1)) {
    $r = $outRows | Where-Object { $_.Row -eq $ry -and $_.Col -eq $rx }
    if (-not $r) { $line += '  ..  ' }
    elseif ($r.Verdict -eq 'ART') { $line += '  ##  ' }
    else { $line += '  __  ' }
  }
  $line
}
''
foreach ($r in $outRows) {
  '  r{0} c{1} ({2,3},{3,3}) colours={4,5} lum={5,5} sd={6,5} edge={7,5}  {8}' -f `
    $r.Row,$r.Col,$r.X,$r.Y,$r.Colours,$r.MeanLum,$r.Sd,$r.Edge,$r.Verdict
}
''
'  ART cells : {0}' -f @($outRows | Where-Object { $_.Verdict -eq 'ART' }).Count
'  EMPTY     : {0}' -f @($outRows | Where-Object { $_.Verdict -eq 'EMPTY' }).Count
