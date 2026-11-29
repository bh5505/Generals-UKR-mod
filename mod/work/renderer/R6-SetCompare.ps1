# R6-SetCompare.ps1 - set-level comparison at native 60x48 on identical subjects.
# Measures the user's three original complaints directly:
#   pale      -> mean luminance + how many cells sit above the "washed out" line
#   samey     -> max pairwise luminance correlation across the set
#   tiled bg  -> corner-patch std dev (background cleanliness) and bg uniqueness
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$baseDir = Join-Path $root 'mod\work\renderer'
Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6Images.cs')))     -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $baseDir 'R6SetStats.cs')))   -ReferencedAssemblies @('System','System.Drawing','System.Core') -Language CSharp

$genMap = @{ T64='gen-T64.jpg'; T72='gen-T72.jpg'; CmdCenter='gen-CmdCenter.jpg'; Rebel='gen-Rebel.jpg'; Pickup='gen-Pickup.jpg' }
$order  = @('T64','T72','CmdCenter','Rebel','Pickup')

# build the two sets at native 60x48
$rasterSet = New-Object System.Collections.ArrayList
$genSet    = New-Object System.Collections.ArrayList

foreach ($n in $order) {
  $tga = Join-Path $baseDir ('out\' + $n + '_60.tga')
  $pw=0;$ph=0; $px = [R6Images]::ReadTgaTopDown($tga,[ref]$pw,[ref]$ph)
  $c = New-Object R6SetStats+Cell
  $c.Name = $n; $c.Px = $px; $c.W = $pw; $c.H = $ph
  [void]$rasterSet.Add($c)

  $g = [R6Images]::LoadBitmap((Join-Path $baseDir ('gen\' + $genMap[$n])))
  $cr = [R6Images]::CentreCrop($g, 1.25)
  $s60 = [R6Images]::Resize($cr, 60, 48)
  $gw=0;$gh=0; $gpx = [R6Images]::BitmapToRgba($s60,[ref]$gw,[ref]$gh)
  $c2 = New-Object R6SetStats+Cell
  $c2.Name = $n; $c2.Px = $gpx; $c2.W = $gw; $c2.H = $gh
  [void]$genSet.Add($c2)
  $g.Dispose(); $cr.Dispose(); $s60.Dispose()
}

function Measure-Set($set, [string]$label) {
  Write-Host ('=== ' + $label + ' (native 60x48, ' + $set.Count + ' cells) ===')
  $lums=@(); $sats=@(); $edges=@(); $bgsd=@()
  foreach ($c in $set) {
    $s = [R6SetStats]::CellStats($c.Px, $c.W, $c.H)
    $lums += $s[0]; $sats += $s[1]; $edges += $s[2]
    $bgsd += [R6SetStats]::BgStdDev($c.Px, $c.W, $c.H)
    Write-Host ('  {0,-11} lum={1,5:N1} sat={2:N3} edge={3,5:N1} bgSD={4,5:N2}' -f $c.Name,$s[0],$s[1],$s[2],$bgsd[$bgsd.Count-1])
  }
  $maxCorr = 0.0; $maxPair = ''
  for ($i=0; $i -lt $set.Count; $i++) {
    for ($j=$i+1; $j -lt $set.Count; $j++) {
      $r = [R6SetStats]::LumCorr($set[$i].Px,$set[$i].W,$set[$i].H,$set[$j].Px,$set[$j].W,$set[$j].H)
      if ([Math]::Abs($r) -gt $maxCorr) { $maxCorr = [Math]::Abs($r); $maxPair = $set[$i].Name + '/' + $set[$j].Name }
    }
  }
  $meanLum = ($lums | Measure-Object -Average).Average
  $meanSat = ($sats | Measure-Object -Average).Average
  $meanBg  = ($bgsd | Measure-Object -Average).Average
  $bright  = ($lums | Where-Object { $_ -gt 150 }).Count
  Write-Host ('  MEAN lum={0:N1}  sat={1:N3}  bgSD={2:N2}  maxPairCorr={3:N3} ({4})  cells>150lum={5}' -f `
    $meanLum,$meanSat,$meanBg,$maxCorr,$maxPair,$bright)
  return [pscustomobject]@{
    set=$label; meanLum=[math]::Round($meanLum,1); meanSat=[math]::Round($meanSat,3)
    meanBgSD=[math]::Round($meanBg,2); maxPairCorr=[math]::Round($maxCorr,3); maxPair=$maxPair
    cellsAbove150=$bright; n=$set.Count
  }
}

Write-Host ''
$r1 = Measure-Set $rasterSet 'RASTER (flat-look, shipped pipeline)'
Write-Host ''
$r2 = Measure-Set $genSet    'GENERATED (grok-imagine-image-2.0, cropped)'
Write-Host ''
@($r1,$r2) | Export-Csv -Path (Join-Path $baseDir 'set-compare.csv') -NoTypeInformation -Encoding ASCII
Write-Host ('wrote ' + (Join-Path $baseDir 'set-compare.csv'))
