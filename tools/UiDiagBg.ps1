# UiDiagBg.ps1 - report how much of each cameo the background mask captured.
param(
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$Manifest = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

$rows = @()
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  $rows += [pscustomobject]@{ Name = $p[0]; Texture = $p[1]; L = [int]$p[4]; T = [int]$p[5]; R = [int]$p[6]; B = [int]$p[7] }
}
foreach ($tol in @(0.16, 0.24, 0.32, 0.40)) {
  $tot = 0.0; $n = 0; $low = @()
  foreach ($r in $rows) {
    $img = CLoadBase $TexDir $r.Texture $r.L $r.T $r.R $r.B
    $bg = CBgMask $img $tol
    $c = 0
    for ($i = 0; $i -lt $bg.M.Length; $i++) { if ($bg.M[$i]) { $c++ } }
    $frac = $c / [double]$bg.M.Length
    $tot += $frac; $n++
    if ($frac -lt 0.25) { $low += ("{0}({1:P0})" -f $r.Name, $frac) }
  }
  "tol={0:0.00}  mean bg coverage={1:P0}  under-25%: {2}" -f $tol, ($tot / $n), ($low -join ' ')
}
