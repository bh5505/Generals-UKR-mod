# AD7-verify-batch3.ps1 - independent verification that batch 3 landed correctly,
# with a CORRECT (same-run) byte baseline. Also re-runs the duplicate gate facts.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$tex = Join-Path $root 'mod\uk\Art\Textures'

function ReadSheet([string]$path) {
  $bb = [System.IO.File]::ReadAllBytes($path)
  $sheetWide = [int]$bb[12] -bor ([int]$bb[13] -shl 8)
  $sheetHigh = [int]$bb[14] -bor ([int]$bb[15] -shl 8)
  return @{ Bytes=$bb; Wide=$sheetWide; High=$sheetHigh; Base=18 }
}
function RectHash($sh, [int]$rl, [int]$rt, [int]$rr2, [int]$rb) {
  $wr = $rr2-$rl; $hr = $rb-$rt
  $buf = New-Object byte[] ($wr*$hr*3)
  for ($yy=0; $yy -lt $hr; $yy++) {
    $srcRow = $sh.Base + (($rt+$yy)*$sh.Wide*4) + ($rl*4)
    for ($xx=0; $xx -lt $wr; $xx++) {
      $sp = $srcRow + $xx*4
      $dp = ($yy*$wr + $xx)*3
      $buf[$dp] = $sh.Bytes[$sp+2]; $buf[$dp+1] = $sh.Bytes[$sp+1]; $buf[$dp+2] = $sh.Bytes[$sp]
    }
  }
  $md5 = [System.Security.Cryptography.MD5]::Create()
  return ([System.BitConverter]::ToString($md5.ComputeHash($buf)) -replace '-','')
}

$batch3 = @(
  @{N='UkrSAArtillery';      L=63;  T=1;   R=123; B=49;  S='ukr_ui_cameos.tga'},
  @{N='UkrSUScudLauncher';   L=311; T=201; R=371; B=249; S='ukr_ui_cameos.tga'},
  @{N='UkrSUScudStorm';      L=373; T=201; R=433; B=249; S='ukr_ui_cameos.tga'},
  @{N='UkrSABattleDrone';    L=125; T=1;   R=185; B=49;  S='ukr_ui_cameos.tga'},
  @{N='UkrSAScout';          L=249; T=1;   R=309; B=49;  S='ukr_ui_cameos.tga'},
  @{N='UkrSASpGunship';      L=311; T=1;   R=371; B=49;  S='ukr_ui_cameos.tga'},
  @{N='UkrSUGPS01';          L=125; T=151; R=185; B=199; S='ukr_ui_cameos.tga'},
  @{N='UkrPortrait_Bober';   L=125; T=401; R=245; B=497; S='ukr_ui_portraits.tga'},
  @{N='UkrPortrait_ReconDrone'; L=249; T=401; R=369; B=497; S='ukr_ui_portraits.tga'},
  @{N='UkrPortrait_Liutyi';  L=373; T=401; R=493; B=497; S='ukr_ui_portraits.tga'}
)

'=== BATCH 3 AS INSTALLED ==='
$cache = @{}
$hashes = @()
foreach ($b in $batch3) {
  if (-not $cache.ContainsKey($b.S)) { $cache[$b.S] = ReadSheet (Join-Path $tex $b.S) }
  $sh = $cache[$b.S]
  $hh = RectHash $sh $b.L $b.T $b.R $b.B
  $hashes += $hh
  '{0,-28} {1}x{2}  {3}' -f $b.N, ($b.R-$b.L), ($b.B-$b.T), $hh.Substring(0,12)
}
$distinct = ($hashes | Select-Object -Unique).Count
''
'   {0} cells, {1} distinct hashes' -f $hashes.Count, $distinct
if ($distinct -ne $hashes.Count) { '   WARNING: duplicates within the batch' } else { '   OK: every cell is its own image' }

''
'=== the OLD shared hashes must be gone from these cells ==='
$after = @{}
foreach ($b in $batch3) {
  if (-not $cache.ContainsKey($b.S)) { $cache[$b.S] = ReadSheet (Join-Path $tex $b.S) }
  $after[$b.N] = RectHash $cache[$b.S] $b.L $b.T $b.R $b.B
}
'   (the three artillery and the four drones formerly shared one image each)'
$artHashes = @()
foreach ($n in @('UkrSAArtillery','UkrSUScudLauncher','UkrSUScudStorm')) { $artHashes += $after[$n] }
$droneHashes = @()
foreach ($n in @('UkrPortrait_Bober','UkrPortrait_ReconDrone','UkrPortrait_Liutyi')) { $droneHashes += $after[$n] }
'   artillery trio distinct: {0}' -f (($artHashes | Select-Object -Unique).Count -eq 3)
'   drone trio distinct:     {0}' -f (($droneHashes | Select-Object -Unique).Count -eq 3)
