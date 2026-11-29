# AD9-exactdup.ps1 - byte-exact comparison of the flagged duplicate sheet cells.
# No hashing heuristics: compare every pixel of every channel.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex  = Join-Path $root 'mod\uk\Art\Textures'

function ReadTgaTop([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8)
  $top = [bool](([int]$b[17]) -band 0x20)
  $off = 18 + [int]$b[0]
  $rgb = New-Object byte[] ($w * $h * 3)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    $srow = $off + $sy * $w * $div
    for ($x = 0; $x -lt $w; $x++) {
      $i = $srow + $x * $div; $d = ($y * $w + $x) * 3
      $rgb[$d]=$b[$i+2]; $rgb[$d+1]=$b[$i+1]; $rgb[$d+2]=$b[$i]
    }
  }
  return [pscustomobject]@{ W=$w; H=$h; RGB=$rgb }
}

$sheet = ReadTgaTop (Join-Path $tex 'ukr_ui_portraits.tga')

function CmpCell($ax,$ay,$bx,$by,$cw,$ch) {
  $diffPx = 0; $maxDelta = 0; $sumDelta = 0
  for ($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    $i = (($ay+$y)*$sheet.W + ($ax+$x))*3
    $j = (($by+$y)*$sheet.W + ($bx+$x))*3
    $d = [Math]::Abs([int]$sheet.RGB[$i]   - [int]$sheet.RGB[$j])
    $d2= [Math]::Abs([int]$sheet.RGB[$i+1] - [int]$sheet.RGB[$j+1])
    $d3= [Math]::Abs([int]$sheet.RGB[$i+2] - [int]$sheet.RGB[$j+2])
    $m = [Math]::Max($d,[Math]::Max($d2,$d3))
    if ($m -gt 0) { $diffPx++ }
    if ($m -gt $maxDelta) { $maxDelta = $m }
    $sumDelta += $d + $d2 + $d3
  }}
  $total = $cw*$ch
  return [pscustomobject]@{
    DiffPx = $diffPx
    Pct    = [Math]::Round(100.0*$diffPx/$total,3)
    Max    = $maxDelta
    MeanD  = [Math]::Round($sumDelta/(3.0*$total),4)
    Identical = ($diffPx -eq 0)
  }
}

$groups = @(
  @{ Name='4x INFANTRY'; Cells=@( @(125,1,'Saper'), @(249,1,'Strilets'), @(621,1,'Diversant'), @(745,1,'TrophyTeam') ) },
  @{ Name='2x MOB';      Cells=@( @(869,1,'Volunteer'), @(1,101,'Mobilisation') ) },
  @{ Name='2x HIMARS';   Cells=@( @(497,101,'Himars battery'), @(497,301,'Himars mobile') ) },
  @{ Name='2x MINE';     Cells=@( @(373,201,'ControlledMine'), @(497,401,'RebuildSite') ) },
  @{ Name='3x DRONE';    Cells=@( @(125,401,'Bober'), @(249,401,'ReconDrone'), @(373,401,'Liutyi') ) }
)

foreach ($g in $groups) {
  Write-Output "=== $($g.Name) ==="
  $first = $g.Cells[0]
  for ($k=1; $k -lt $g.Cells.Count; $k++) {
    $o = $g.Cells[$k]
    $r = CmpCell $first[0] $first[1] $o[0] $o[1] 120 96
    Write-Output ("  {0,-16} vs {1,-16} diffPx={2,5} ({3,7}%) maxDelta={4,3} meanDelta={5}  IDENTICAL={6}" -f $first[2],$o[2],$r.DiffPx,$r.Pct,$r.Max,$r.MeanD,$r.Identical)
  }
}

Write-Output ''
Write-Output '=== NEGATIVE CONTROL (must NOT be identical) ==='
$r = CmpCell 125 1 125 301 120 96
Write-Output ("  Saper(infantry) vs Pickup(vehicle) diffPx={0} ({1}%) IDENTICAL={2}" -f $r.DiffPx,$r.Pct,$r.Identical)
$r2 = CmpCell 249 301 373 301 120 96
Write-Output ("  Shilka vs DemolitionTruck         diffPx={0} ({1}%) IDENTICAL={2}" -f $r2.DiffPx,$r2.Pct,$r2.Identical)
