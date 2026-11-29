# AD-Decals.ps1 - find and measure every flag/marking decal in the round-6 cameo set.
#
# WHY: a crisp decal reads as a sticker pasted on. The tell is measurable and geometric, not
# merely "brightness": a decal is an AXIS-ALIGNED RECTANGLE of near-uniform colour. A painted
# stencil or worn fabric panel is irregular, mottled, and its edges are broken.
#
# Metrics (all measured on the flag-coloured pixel mask):
#   FILL   - fraction of the mask's bounding box that is actually flag-coloured.
#            A crisp rectangular decal -> ~1.00.  A ragged painted mark -> well below.
#   UNI    - mean per-colour-family luminance SD inside the mask. A flat decal -> low.
#   EDGE   - mean |luminance step| across the mask boundary. A hard decal -> high.
#   CRISP  = (FILL >= 0.86) AND (UNI <= 14) AND (EDGE >= 40)
param(
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$tex = Join-Path $root 'mod\uk\Art\Textures'

function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8); $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y; $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j]))
    }
  }
  return $bmp
}

# returns a mask: 0 = none, 1 = flag blue, 2 = flag yellow
function DecalMask($bmp, [int]$w, [int]$h) {
  $m = [int[]]::new($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $R = [int]$c.R; $G = [int]$c.G; $B = [int]$c.B
      $mx = [Math]::Max($R, [Math]::Max($G, $B)); $mn = [Math]::Min($R, [Math]::Min($G, $B))
      $sat = if ($mx -eq 0) { 0.0 } else { ($mx - $mn) / [double]$mx }
      if ($B -gt 45 -and ($B - $R) -gt 28 -and ($B - $G) -gt 14 -and $sat -gt 0.32) { $m[$y * $w + $x] = 1 }
      elseif ($R -gt 110 -and $G -gt 85 -and ($R - $B) -gt 55 -and ($G - $B) -gt 42 -and $sat -gt 0.45) { $m[$y * $w + $x] = 2 }
    }
  }
  return ,$m
}

function Measure-Decals($bmp, [int]$w, [int]$h, [string]$name) {
  $m = DecalMask $bmp $w $h
  $total = 0; $x0 = 99999; $x1 = -1; $y0 = 99999; $y1 = -1
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      if ($m[$y * $w + $x] -eq 0) { continue }
      $total++
      if ($x -lt $x0) { $x0 = $x }; if ($x -gt $x1) { $x1 = $x }
      if ($y -lt $y0) { $y0 = $y }; if ($y -gt $y1) { $y1 = $y }
    }
  }
  if ($total -lt 12) { return @{ Name = $name; Pct = 0.0; Fill = 0.0; Uni = 0.0; Edge = 0.0; Crisp = $false; N = $total } }

  $boxArea = ($x1 - $x0 + 1) * ($y1 - $y0 + 1)
  if ($boxArea -le 0) { $boxArea = 1 }
  $fill = $total / [double]$boxArea

  # per-colour-family luminance SD
  $uni = 0.0; $fams = 0
  foreach ($fam in @(1, 2)) {
    $vals = New-Object 'System.Collections.Generic.List[double]'
    for ($y = $y0; $y -le $y1; $y++) {
      for ($x = $x0; $x -le $x1; $x++) {
        if ($m[$y * $w + $x] -ne $fam) { continue }
        $c = $bmp.GetPixel($x, $y)
        $vals.Add(0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B)
      }
    }
    if ($vals.Count -lt 8) { continue }
    $mean = ($vals | Measure-Object -Average).Average
    $var = 0.0
    foreach ($v in $vals) { $var += ($v - $mean) * ($v - $mean) }
    $uni += [Math]::Sqrt($var / $vals.Count)
    $fams++
  }
  if ($fams -gt 0) { $uni = $uni / $fams }

  # boundary step
  $steps = New-Object 'System.Collections.Generic.List[double]'
  for ($y = 1; $y -lt ($h - 1); $y++) {
    for ($x = 1; $x -lt ($w - 1); $x++) {
      $i = $y * $w + $x
      if ($m[$i] -eq 0) { continue }
      foreach ($d in @(-1, 1, -$w, $w)) {
        $nb = $i + $d
        if ($m[$nb] -ne 0) { continue }
        $nx = $nb % $w; $ny = [int][Math]::Floor($nb / $w)
        if ($ny -lt 0 -or $ny -ge $h) { continue }
        $a = $bmp.GetPixel($x, $y); $b = $bmp.GetPixel($nx, $ny)
        $la = 0.2126 * $a.R + 0.7152 * $a.G + 0.0722 * $a.B
        $lb = 0.2126 * $b.R + 0.7152 * $b.G + 0.0722 * $b.B
        $steps.Add([Math]::Abs($la - $lb))
      }
    }
  }
  $edgeVal = if ($steps.Count -gt 0) { ($steps | Measure-Object -Average).Average } else { 0.0 }
  $isCrisp = ($fill -ge 0.86) -and ($uni -le 14.0) -and ($edgeVal -ge 40.0) -and (($total / [double]($w * $h)) -ge 0.001)
  return @{ Name = $name; Pct = (100.0 * $total / ($w * $h)); Fill = $fill; Uni = $uni; Edge = $edgeVal; Crisp = $isCrisp; N = $total }
}

if ($SelfTest) {
  '=== SELF-TEST: the crisp-decal rule must FIRE on a hard rectangle and PASS on a worn patch ==='
  $w = 120; $h = 96
  $crisp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $crisp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 46, 50, 56)) } }
  for ($y = 40; $y -lt 60; $y++) { for ($x = 70; $x -lt 100; $x++) {
      if ($y -lt 50) { $crisp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 0, 87, 183)) }
      else { $crisp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 255, 215, 0)) } } }
  $mc = Measure-Decals $crisp $w $h 'crisp'
  "  crisp decal : fill={0,5:N2} uni={1,5:N2} edge={2,6:N2} pct={3,5:N2} -> CRISP={4}" -f $mc.Fill, $mc.Uni, $mc.Edge, $mc.Pct, $mc.Crisp

  $worn = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $worn.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 46, 50, 56)) } }
  $rnd = New-Object System.Random(7)
  for ($y = 40; $y -lt 60; $y++) { for ($x = 70; $x -lt 100; $x++) {
      $onEdge = ($x -le 71 -or $x -ge 98 -or $y -le 41 -or $y -ge 58)
      if ($onEdge -and ($rnd.Next(0, 100) -lt 60)) { continue }
      $j = $rnd.Next(-26, 27)
      if ($y -lt 50) { $worn.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [Math]::Max(0,(0 + [int]($j * 0.5))), [Math]::Max(0,(87 + [int]($j * 0.6))), [Math]::Max(0,(183 + $j)))) }
      else { $worn.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [Math]::Min(255,(255 + [int]($j * 0.4))), [Math]::Min(255,(215 + [int]($j * 0.5))), [Math]::Max(0,(0 + [int]($j * 0.5))))) } } }
  $mw = Measure-Decals $worn $w $h 'worn'
  "  worn marking: fill={0,5:N2} uni={1,5:N2} edge={2,6:N2} pct={3,5:N2} -> CRISP={4}" -f $mw.Fill, $mw.Uni, $mw.Edge, $mw.Pct, $mw.Crisp
  # a plate with NO marking must not be flagged either
  $none = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) { for ($x = 0; $x -lt $w; $x++) { $none.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 46, 50, 56)) } }
  $mn = Measure-Decals $none $w $h 'none'
  "  no marking  : fill={0,5:N2} uni={1,5:N2} edge={2,6:N2} pct={3,5:N2} -> CRISP={4}" -f $mn.Fill, $mn.Uni, $mn.Edge, $mn.Pct, $mn.Crisp
  $crisp.Dispose(); $worn.Dispose(); $none.Dispose()
  $ok = ($mc.Crisp) -and (-not $mw.Crisp) -and (-not $mn.Crisp)
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

'=== flag / marking census across the round-6 cameo set ==='
'{0,-26} {1,6} {2,7} {3,7} {4,7} {5}' -f 'file', 'flag%', 'fill', 'uni', 'edge', 'verdict'
$files = @(
  'ukr_port_t64.tga', 'ukr_port_t72.tga', 'ukr_port_abrams.tga', 'ukr_port_trophy.tga',
  'ukr_port_cmdcenter.tga', 'ukr_port_officershouse.tga', 'ukr_port_shtab.tga', 'ukr_port_ccrear.tga',
  'HromPortrait_192.tga', 'MelnykPortrait_192.tga', 'ZelenskyPortrait_192.tga'
)
$flagged = 0
foreach ($f in $files) {
  $p = Join-Path $tex $f
  if (-not (Test-Path $p)) { continue }
  $bmp = ReadTgaTopDown $p
  $aw = 120; $ah = 96
  if ($f -match 'Portrait_192') { $aw = 192; $ah = 192 }
  $r = Measure-Decals $bmp $aw $ah $f
  if ($r.Crisp) { $flagged++ }
  $v = if ($r.N -lt 12) { '(no marking)' } elseif ($r.Crisp) { '<-- CRISP DECAL' } else { 'painted/worn ok' }
  '{0,-26} {1,6:N2} {2,7:N2} {3,7:N2} {4,7:N2}  {5}' -f $f, $r.Pct, $r.Fill, $r.Uni, $r.Edge, $v
  $bmp.Dispose()
}
''
"crisp decals detected: $flagged"
'CRISP = fill >= 0.86 AND uni <= 14 AND edge >= 40 (an axis-aligned, flat, hard-edged rectangle)'
