# r6-segcheck.ps1 - band-metric row segmentation probe on a 120x96 cameo.
# Reports, per horizontal scanline, the brightest horizontal run (the "hull top"), so I can
# see whether a tank has a barrel, a turret, a hull and two tracks in the right vertical order.
param([Parameter(Mandatory=$true)][string]$Path, [double]$BgTol = 34)
$ErrorActionPreference='Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
if (-not ('R6Img.Img' -as [type])) {
  Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
}
$im = [R6Img.Img]::Load((Resolve-Path $Path).Path)
$W = $im.W; $H = $im.H
$subj = [R6Img.Sil]::BackgroundFill($im, $BgTol)
$big = [R6Img.Sil]::Largest($im, $subj)
Write-Host ("FILE " + [IO.Path]::GetFileName($Path) + "  " + $W + "x" + $H)
# per-row coverage profile
$prof = New-Object double[] $H
for ($y = 0; $y -lt $H; $y++) {
  $c = 0
  for ($x = 0; $x -lt $W; $x++) { if ($big[$y * $W + $x]) { $c++ } }
  $prof[$y] = $c / [double]$W
}
# print rows where coverage changes materially
$last = -1
Write-Host "ROW  cov  bar"
for ($y = 0; $y -lt $H; $y++) {
  $v = [int][Math]::Round($prof[$y] * 100)
  if ([Math]::Abs($v - $last) -ge 3) {
    $bar = ('#' * [int][Math]::Round($v / 2))
    Write-Host ("{0,3}  {1,3}  {2}" -f $y, $v, $bar)
    $last = $v
  }
}
# vertical slabs: where does coverage cross 50% of the widest row?
$maxc = 0
for ($y = 0; $y -lt $H; $y++) { if ($prof[$y] -gt $maxc) { $maxc = $prof[$y] } }
$top = -1; $bot = -1
for ($y = 0; $y -lt $H; $y++) { if ($prof[$y] -gt $maxc * 0.25) { if ($top -lt 0) { $top = $y }; $bot = $y } }
Write-Host ("band top={0} bot={1} height={2}" -f $top, $bot, ($bot - $top + 1))
