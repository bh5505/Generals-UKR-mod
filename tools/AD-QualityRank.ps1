# AD-QualityRank.ps1 - rank every VISIBLE cell by how illustrated it is.
#
# Two independent measures, because neither alone is enough:
#   Colours  - distinct RGB count. A flat fill has few; illustration has hundreds.
#   Edge     - mean absolute luma gradient. A flat drawing has smooth boundaries only;
#              a painted one has internal texture.
# A cell that is LOW on both is a flat shape ("coloured blob"). A cell that is HIGH on
# colours but LOW on edge is a soft gradient with no subject. A cell that is LOW on colours
# but HIGH on edge is a crisp flat-colour cartoon - legible at 60x48, and worth keeping.
#
# Prints a ranked table plus explicit bands, and writes CSV.
# Pure ASCII. Read-only. Reuses AD-FinalAudit's measurements so the two never disagree.
param(
  [string]$Csv   = 'mod\work\review-ring\AD-final-audit.csv',
  [string]$Out   = 'mod\work\review-ring\AD-rank.csv',
  [int]$LowColours = 320,
  [double]$LowEdge = 2.6
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$rows = Import-Csv (Join-Path $root $Csv)
$vis = @($rows | Where-Object { $_.Visible -eq 'VISIBLE' })

$ranked = @()
foreach ($r in $vis) {
  $c = [int]$r.Colours
  $e = [double]$r.Edge
  $band = 'OK'
  if ($r.Class -eq 'BLANK') { $band = 'BLANK' }
  elseif ($c -lt 200) { $band = 'FLAT-EXTREME' }
  elseif ($c -lt $LowColours -and $e -lt $LowEdge) { $band = 'FLAT' }
  elseif ($c -lt $LowColours) { $band = 'THIN' }
  $ranked += [pscustomobject]@{
    Name=$r.Name; Sheet=$r.Sheet; Size=$r.Size
    Colours=$c; Edge=$e; Sd=$r.Sd; Band=$band; Refs=$r.Refs
  }
}
$ranked | Export-Csv -Path (Join-Path $root $Out) -NoTypeInformation -Encoding ASCII

'=== visible-cell quality rank ({0} visible cells) ===' -f $ranked.Count
''
foreach ($b in @('BLANK','FLAT-EXTREME','FLAT','THIN')) {
  $g = @($ranked | Where-Object { $_.Band -eq $b } | Sort-Object Colours)
  '--- {0}  ({1}) ---' -f $b, $g.Count
  foreach ($r in $g) {
    '   {0,-28} {1,-7} {2,-24} c={3,5} edge={4,5}' -f $r.Name,$r.Size,$r.Sheet,$r.Colours,$r.Edge
  }
  ''
}
'--- worst 25 by colour count (any band) ---'
foreach ($r in ($ranked | Sort-Object Colours | Select-Object -First 25)) {
  '   {0,-28} c={1,5} edge={2,5} {3,-12} {4}' -f $r.Name,$r.Colours,$r.Edge,$r.Band,$r.Refs
}
''
'thresholds used: FLAT-EXTREME <200 colours; FLAT <{0} colours AND edge <{1}; THIN <{0} colours' -f $LowColours,$LowEdge
'CSV: {0}' -f $Out
