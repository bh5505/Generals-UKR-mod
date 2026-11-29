# Reconcile-Cells.ps1 - ONE careful measurement, explicit [int] casts everywhere.
# Reconciles the disagreement between Triage-DupCells (which used [byte] -shl and silently
# truncated every channel above the first) and Measure-CellFlatness (which did not).
param([switch]$SelfTest)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root

function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off; Path = $p }
}
# the ONLY correct way to build the key: every channel cast to [int] BEFORE shifting
function Cell-Raw($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $buf = New-Object 'byte[]' ($cw * $ch * 3)
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $k = 0; $sum = 0L
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = $T + $y
    if (-not $img.Top) { $sy = $img.H - 1 - $sy }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      if ($o + 2 -ge $img.B.Length) { continue }
      $rv = [int]$img.B[$o + 2]; $gv = [int]$img.B[$o + 1]; $bv = [int]$img.B[$o]
      $buf[$k] = [byte]$rv; $buf[$k + 1] = [byte]$gv; $buf[$k + 2] = [byte]$bv; $k += 3
      $key = ($rv -shl 16) -bor ($gv -shl 8) -bor $bv
      [void]$set.Add($key)
      $sum += $rv + $gv + $bv
    }
  }
  if ($k -eq 0) { return $null }
  $md5 = [System.BitConverter]::ToString(
    [System.Security.Cryptography.MD5]::Create().ComputeHash($buf)).Replace('-', '')
  [pscustomobject]@{ Hash = $md5; Colours = $set.Count; Px = ($k / 3); Sum = $sum }
}

# ---------------------------------------------------------------- SELF TEST
if ($SelfTest) {
  '=== SELF TEST: does the colour count see all three channels? ==='
  # a 2x1 image: pure red and pure blue. Correct count = 2.
  # The [byte] -shl bug collapses both to key 0 -> count 1.
  $w = 2; $h = 1
  $bytes = New-Object 'byte[]' (18 + $w * $h * 4)
  $bytes[2] = 2; $bytes[12] = $w; $bytes[14] = $h; $bytes[16] = 32; $bytes[17] = 0x20
  # BGRA pixels: red (0,0,255,255) and blue (255,0,0,255)
  $bytes[18] = 0; $bytes[19] = 0; $bytes[20] = 255; $bytes[21] = 255
  $bytes[22] = 255; $bytes[23] = 0; $bytes[24] = 0; $bytes[25] = 255
  $tmp = Join-Path $env:TEMP ('recon-selftest-' + [Guid]::NewGuid().ToString('N') + '.tga')
  [System.IO.File]::WriteAllBytes($tmp, $bytes)
  $img = Read-Tga $tmp
  $r = Cell-Raw $img 0 0 2 1
  Remove-Item $tmp -Force
  '   red vs blue distinct colours : {0} (expect 2)' -f $r.Colours
  if ($r.Colours -eq 2) { 'RESULT: PASS - all three channels are in the key'; exit 0 }
  'RESULT: FAIL - channel collapse is back; do not trust any colour count'
  exit 1
}

# ---------------------------------------------------------------- real run
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$imgs = @{}; $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4] }
    if ($ln -match '^\s*End\s*$') { $imgs[$cur.Name] = [pscustomobject]$cur; $cur = $null }
  }
}
$cache = @{}
$names = @(
  'UkrPortrait_Barracks','UkrCap_kazarma_P','UkrPortrait_Himars','UkrPortrait_HimarsMobile',
  'UkrPortrait_ControlledMine','UkrPortrait_RebuildSite','UkrPortrait_AidDepot','UkrCap_aid_P',
  'UkrPortrait_Volunteer','UkrPortrait_Mobilisation','UkrSUHeadquarters','UkrSUPalace',
  'UkrSNMig','UkrSSMigArmor','ukr_sci_repair','ukr_act_repair',
  'UkrPortrait_Bober','UkrPortrait_ReconDrone','UkrPortrait_Liutyi'
)
'{0,-28} {1,-26} {2} {3,6} {4,7} {5}' -f 'cell', 'texture', 'hash(12)', 'colours', 'meanPx', 'rect'
$rows = @()
foreach ($n in $names) {
  $im = $imgs[$n]; if (-not $im) { '{0,-28} MISSING' -f $n; continue }
  if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
  $r = Cell-Raw $cache[$im.Tex] $im.L $im.T $im.R $im.B
  $mean = [Math]::Round($r.Sum / ($r.Px * 3.0), 1)
  '{0,-28} {1,-26} {2} {3,6} {4,7} [{5},{6}]' -f $n, $im.Tex, $r.Hash.Substring(0, 12), $r.Colours, $mean, $im.L, $im.T
  $rows += [pscustomobject]@{ Name = $n; Hash = $r.Hash; Col = $r.Colours }
}
''
'=== groups that STILL collide under the corrected measurement ==='
$g = $rows | Group-Object Hash | Where-Object { $_.Count -gt 1 }
if ($g) { $g | ForEach-Object { '   {0}x : {1}' -f $_.Count, (($_.Group | ForEach-Object { $_.Name }) -join ' = ') } }
else { '   none' }
''
'=== sanity: distinct-colour spread across the 19 cells (a real picture has thousands) ==='
($rows | Sort-Object Col | ForEach-Object { '   {0,-28} {1,6} colours' -f $_.Name, $_.Col })
