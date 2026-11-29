# A19-RetailGradeTarget.ps1 - measure mean luminance / saturation / contrast of the RETAIL
# cameo rects (the grade our game captures should sit at). Uses DdsOps ReadTga on the
# extracted base pages in mod\work\ui\base.
param(
  [string]$Manifest = 'mod\work\ui\manifest.tsv',
  [string]$BaseDir = 'mod\work\ui\base',
  [int]$MaxCells = 20
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$rows = Import-Csv $Manifest -Delimiter "`t"
$cache = @{}
$stats = New-Object System.Collections.ArrayList
foreach ($r in $rows) {
  $tex = $r.texture
  if (-not $cache.ContainsKey($tex)) {
    $p = Join-Path $BaseDir $tex
    if (-not (Test-Path $p)) { $cache[$tex] = $null; continue }
    $cache[$tex] = ReadTga $p
  }
  $t = $cache[$tex]
  if (-not $t) { continue }
  $l0 = [int]$r.left; $t0 = [int]$r.top; $w = [int]$r.w; $h = [int]$r.h
  $lum = 0.0; $sat = 0.0; $n = 0
  for ($y = $t0; $y -lt $t0 + $h; $y++) {
    for ($x = $l0; $x -lt $l0 + $w; $x++) {
      $p = $t.Px[$y * 512 + $x]
      $cr = ($p -shr 16) -band 0xFF; $cg = ($p -shr 8) -band 0xFF; $cb = $p -band 0xFF
      $lum += (0.299 * $cr + 0.587 * $cg + 0.114 * $cb)
      $mx = [Math]::Max($cr, [Math]::Max($cg, $cb)); $mn = [Math]::Min($cr, [Math]::Min($cg, $cb))
      $sat += if ($mx -gt 0) { ($mx - $mn) / $mx } else { 0 }
      $n++
    }
  }
  if ($n -eq 0) { continue }
  [void]$stats.Add([pscustomobject]@{
    name = $r.name
    lum  = [Math]::Round($lum / $n, 1)
    sat  = [Math]::Round(($sat / $n) * 100, 1)
  })
  if ($stats.Count -ge $MaxCells) { break }
}
$gl = ($stats | Measure-Object lum -Average).Average
$gs = ($stats | Measure-Object sat -Average).Average
$stats | Format-Table -AutoSize | Out-String -Width 80
'RETAIL GRADE TARGET over {0} cameos: mean lum = {1:N1}, mean saturation = {2:N1}%' -f $stats.Count, $gl, $gs
