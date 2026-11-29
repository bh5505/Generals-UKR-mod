# Compare-CellToRender.ps1 - does each shipped atlas cell actually carry ITS OWN object's render?
# Method: 8x8 mean-RGB signature per image (scale invariant), nearest-neighbour match.
# If cell X's nearest stencil render is a DIFFERENT identity, the cell is showing the wrong subject.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off }
}
function Sig-Rect($img, [int]$L, [int]$T, [int]$R, [int]$Bt, [int]$N = 8) {
  $cw = $R - $L; $ch = $Bt - $T
  $acc = New-Object 'double[]' ($N * $N * 4)
  for ($gy = 0; $gy -lt $N; $gy++) {
    for ($gx = 0; $gx -lt $N; $gx++) {
      $x0 = $L + [int]($cw * $gx / $N); $x1 = $L + [int]($cw * ($gx + 1) / $N)
      $y0 = $T + [int]($ch * $gy / $N); $y1 = $T + [int]($ch * ($gy + 1) / $N)
      $sr = 0.0; $sg = 0.0; $sb = 0.0; $sc = 0
      for ($y = $y0; $y -lt $y1; $y++) {
        $sy = if ($img.Top) { $y } else { $img.H - 1 - $y }
        for ($x = $x0; $x -lt $x1; $x++) {
          $o = $img.Off + (($sy * $img.W) + $x) * $img.D
          if ($o + 2 -ge $img.B.Length) { continue }
          $sr += $img.B[$o + 2]; $sg += $img.B[$o + 1]; $sb += $img.B[$o]; $sc++
        }
      }
      $k = (($gy * $N) + $gx) * 4
      if ($sc -gt 0) { $acc[$k] = $sr / $sc; $acc[$k + 1] = $sg / $sc; $acc[$k + 2] = $sb / $sc }
      $acc[$k + 3] = 1
    }
  }
  return , $acc
}
function Sig-Dist($a, $b) {
  $s = 0.0
  for ($i = 0; $i -lt $a.Length; $i += 4) {
    $dr = $a[$i] - $b[$i]; $dg = $a[$i + 1] - $b[$i + 1]; $db = $a[$i + 2] - $b[$i + 2]
    $s += [Math]::Sqrt($dr * $dr + $dg * $dg + $db * $db)
  }
  return [Math]::Round($s / ($a.Length / 4), 2)
}

# ---- renders ---------------------------------------------------------------
$rdir = Join-Path $root 'mod\work\ui\render\stencil'
$renders = @()
foreach ($f in (Get-ChildItem $rdir -Filter *.tga)) {
  if ($f.Name -notmatch '_(60|69|120)\.tga$') { continue }
  $img = Read-Tga $f.FullName
  $base = $f.Name -replace '_(60|69|120)\.tga$', ''
  $renders += [pscustomobject]@{ Name = $base; Size = $img.W; Sig = (Sig-Rect $img 0 0 $img.W $img.H 8) }
}

# ---- ship cells ------------------------------------------------------------
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
foreach ($ln in $lines) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4] }
    if ($ln -match '^\s*End\s*$') { $imgs += [pscustomobject]$cur; $cur = $null }
  }
}
$cache = @{}
$groups = @(
  @('UkrPortrait_Barracks', 'UkrCap_kazarma_P'),
  @('UkrPortrait_Himars', 'UkrPortrait_HimarsMobile'),
  @('UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite'),
  @('UkrPortrait_AidDepot', 'UkrCap_aid_P'),
  @('UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation'),
  @('UkrSUHeadquarters', 'UkrSUPalace'),
  @('UkrSNMig', 'UkrSSMigArmor'),
  @('ukr_sci_repair', 'ukr_act_repair'),
  @('UkrPortrait_Bober', 'UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi')
)
# renders that are plausible relatives of a cell name
function Related([string]$cell) {
  # map a MappedImage name to render basenames worth comparing
  $set = @($cell)
  if ($cell -match '^UkrCap_(.+?)_P$') { $set += ('UkrCap_' + $Matches[1]); $set += ('UkrPortrait_' + $Matches[1]) }
  if ($cell -match '^UkrPortrait_(.+)$') { $set += ('UkrCap_' + $Matches[1]); $set += ('UkrSU' + $Matches[1]) }
  switch ($cell) {
    'UkrPortrait_Mobilisation' { $set += 'UkrSUAngryMob' }
    'UkrCap_aid_P' { $set += 'UkrSUSupplyCenter' }
    'UkrPortrait_AidDepot' { $set += 'UkrSUSupplyCenter' }
    'ukr_sci_repair' { $set += 'UkrSSRepair'; $set += 'UkrSSJunkRepair' }
    'ukr_act_repair' { $set += 'UkrSSRepair'; $set += 'UkrSSJunkRepair' }
    'UkrPortrait_ReconDrone' { $set += 'ukr_sci_recon'; $set += 'ukr_unit_recon' }
  }
  return $set
}
foreach ($g in $groups) {
  ''
  '================ ' + ($g -join ' = ')
  foreach ($n in $g) {
    $im = $imgs | Where-Object { $_.Name -eq $n } | Select-Object -First 1
    if (-not $im) { '   {0} MISSING' -f $n; continue }
    if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
    $sig = Sig-Rect $cache[$im.Tex] $im.L $im.T $im.R $im.B 8

    # full ranked list of ALL renders, so a wrong subject cannot hide
    $rank = foreach ($r in $renders) { [pscustomobject]@{ N = $r.Name; S = $r.Size; D = (Sig-Dist $sig $r.Sig) } }
    $best = $rank | Sort-Object D | Select-Object -First 4
    '   --- {0}  ({1}x{2} cell)' -f $n, ($im.R - $im.L), ($im.B - $im.T)
    foreach ($b in $best) { '        nearest render: {0,-32} {1,3}px  dist={2}' -f $b.N, $b.S, $b.D }

    # siblings inside the group: is the group's art even internally consistent?
    $sib = foreach ($o in $g) {
      if ($o -eq $n) { continue }
      $om = $imgs | Where-Object { $_.Name -eq $o } | Select-Object -First 1
      if (-not $om) { continue }
      if (-not $cache.ContainsKey($om.Tex)) { $cache[$om.Tex] = Read-Tga (Join-Path $texDir $om.Tex) }
      [pscustomobject]@{ N = $o; D = (Sig-Dist $sig (Sig-Rect $cache[$om.Tex] $om.L $om.T $om.R $om.B 8)) }
    }
    foreach ($s in $sib) { '        vs group-mate {0,-28} dist={1}' -f $s.N, $s.D }
  }
}
