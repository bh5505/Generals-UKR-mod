# QA-PortraitDistinct.ps1 - are the Ukraine faction/general portraits actually DIFFERENT pictures?
#
# WHY THIS EXISTS
#   "Three different portraits" is a claim about pixels. Three distinct sha256 hashes do NOT prove
#   it: a re-encode, a re-save or a 1-bit change also changes the hash. What we need to rule out is
#   "the same face copied three times" (which is what FactionUkraine and FactionUkraineZelenskyy
#   actually were before the 2026-11-29 emblem fix - both pointed at UkrZelenskyPortrait).
#
#   So this tool measures PIXEL DISTANCE between pairs, not file identity.
#
# WHAT IT PROVES
#   DISTINCT  -> mean abs luma difference and correlation both say "different image".
#   SAME      -> the two images are the same render (identical, or within re-encode noise).
#
# WHAT IT DOES NOT PROVE
#   That two DIFFERENT images are two different PEOPLE. Only a human eye can say that. Use this
#   tool to rule out copy-paste, then LOOK at a downscaled composite for the face claim.
#
# SELF-TEST (the part that matters)
#   -SelfTest injects three cases and requires the verdicts to be SAME, SAME, DISTINCT:
#     1. file vs itself                       -> must be SAME  (proves it can say SAME at all)
#     2. file vs file with 3 pixels changed   -> must be SAME  (proves tolerance is not hair-trigger)
#     3. file vs the same file left-right flipped -> must be DISTINCT (proves it detects a REAL change)
#   A check that can only ever say DISTINCT is not a check. Case 1 is the one that proves it is one.
#
# Pure ASCII. PowerShell 5.1.

param(
  [string[]]$Pair = @(),        # "A|B" specs, or use -All
  [string]$Dir = '',
  [switch]$All,                  # compare every pair among -Pair entries (which are then paths)
  [double]$MadMin = 6.0,         # mean abs luma difference (0..255) needed to call DISTINCT
  [double]$RMax = 0.96,          # Pearson r below which the images are called DISTINCT
  [switch]$SelfTest,
  [switch]$Quiet
)

$ErrorActionPreference = 'Stop'
if (-not $Dir) { $Dir = Join-Path (Split-Path -Parent $PSScriptRoot) 'mod\uk\Art\Textures' }

# AGENTS.md trap 7: a PowerShell 5.1 array CLI arg arrives COMMA-JOINED as one string, so
# "-Pair a,b,c" is a single element "a,b,c". Normalise it here or every call silently treats the
# whole list as one filename (which is exactly how this tool failed on its first real invocation).
$Pair = @($Pair | ForEach-Object { $_ -split ',' } | Where-Object { $_ })

function Read-Tga {
  param([string]$Path)
  if (-not (Test-Path $Path)) { throw "no such texture: $Path" }
  $b = [System.IO.File]::ReadAllBytes($Path)
  $idLen = [int]$b[0]
  $type  = [int]$b[2]
  $bpp   = [int]$b[16]
  $desc  = [int]$b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($type -ne 2) { throw ("unsupported TGA type {0} in {1} (want 2 = uncompressed truecolour)" -f $type, $Path) }
  if ($bpp -ne 32 -and $bpp -ne 24) { throw ("unsupported TGA bpp {0} in {1}" -f $bpp, $Path) }
  $step = $bpp / 8
  $start = 18 + $idLen
  $topDown = (($desc -band 0x20) -ne 0)
  $n = $w * $h
  $lum = New-Object 'double[]' $n
  $a   = New-Object 'double[]' $n
  for ($y = 0; $y -lt $h; $y++) {
    $row = if ($topDown) { $y } else { $h - 1 - $y }
    $base = $start + $row * $w * $step
    $o = $y * $w
    for ($x = 0; $x -lt $w; $x++) {
      $p = $base + $x * $step
      $bl = [int]$b[$p]; $g = [int]$b[$p + 1]; $r = [int]$b[$p + 2]
      $lum[$o + $x] = 0.299 * $r + 0.587 * $g + 0.114 * $bl
      $a[$o + $x] = if ($step -eq 4) { [int]$b[$p + 3] } else { 255 }
    }
  }
  return @{ W = $w; H = $h; Lum = $lum; A = $a; Path = $Path }
}

# Compare two images. Returns the measurement; the CALLER decides the verdict against thresholds,
# so the thresholds live in exactly one place and the self-test exercises the same path.
function Crop-Img {
  param($Img, [int]$W, [int]$H)
  $lum = New-Object 'double[]' ($W * $H)
  $a = New-Object 'double[]' ($W * $H)
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $lum[$y * $W + $x] = $Img.Lum[$y * $Img.W + $x]
      $a[$y * $W + $x] = $Img.A[$y * $Img.W + $x]
    }
  }
  return @{ W = $W; H = $H; Lum = $lum; A = $a; Path = $Img.Path }
}
function Compare-Img {
  param($A, $B)
  if ($A.W -ne $B.W -or $A.H -ne $B.H) {
    # The MappedImage blocks declare Coords = Left:0 Top:0 Right:48 Bottom:48 for all of these
    # (portraits are 64x64 textures sampled through a 48x48 rect; the emblem is native 48x48).
    # Comparing the DECLARED region is therefore the faithful comparison - comparing whole files
    # would be comparing unused pixels the UI never draws.
    $w = [Math]::Min($A.W, $B.W); $h = [Math]::Min($A.H, $B.H)
    $A = Crop-Img $A $w $h
    $B = Crop-Img $B $w $h
  }
  $n = $A.W * $A.H
  $s = 0.0
  for ($i = 0; $i -lt $n; $i++) { $s += [Math]::Abs($A.Lum[$i] - $B.Lum[$i]) }
  $mad = $s / $n

  # Pearson r on luminance, which is invariant to a global brightness/contrast shift (a grade change)
  # and therefore does NOT by itself answer "same face". It is a second, independent signal.
  $ma = 0.0; $mb = 0.0
  for ($i = 0; $i -lt $n; $i++) { $ma += $A.Lum[$i]; $mb += $B.Lum[$i] }
  $ma /= $n; $mb /= $n
  $va = 0.0; $vb = 0.0; $cov = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $da = $A.Lum[$i] - $ma; $db = $B.Lum[$i] - $mb
    $cov += $da * $db; $va += $da * $da; $vb += $db * $db
  }
  $r = if ($va -gt 0 -and $vb -gt 0) { $cov / [Math]::Sqrt($va * $vb) } else { 1.0 }

  return @{ Mad = $mad; R = $r }
}

function Get-Verdict {
  param($M)
  if ($M.Mad -ge $script:MadMin -or $M.R -lt $script:RMax) { return 'DISTINCT' }
  return 'SAME'
}

function Flip-LR {
  param($Img)
  $w = $Img.W; $h = $Img.H
  $lum = New-Object 'double[]' ($w * $h)
  $a = New-Object 'double[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $lum[$y * $w + $x] = $Img.Lum[$y * $w + ($w - 1 - $x)]
      $a[$y * $w + $x] = $Img.A[$y * $w + ($w - 1 - $x)]
    }
  }
  return @{ W = $w; H = $h; Lum = $lum; A = $a; Path = '<flipped>' }
}

function Poke-Bytes {
  # returns a COPY of the image structure (not the file) with $Count pixels forced to black/white
  # alternation. Used only by the self-test to inject a small, real, sub-threshold change.
  param($Img, [int]$Count = 3)
  $lum = [double[]]$Img.Lum.Clone()
  $a = [double[]]$Img.A.Clone()
  for ($i = 0; $i -lt $Count; $i++) {
    $idx = [int]($i * 137) % ($Img.W * $Img.H)
    $lum[$idx] = if ($i % 2 -eq 0) { 0.0 } else { 255.0 }
  }
  return @{ W = $Img.W; H = $Img.H; Lum = $lum; A = $a; Path = '<poked>' }
}

# ------------------------------------------------------------------ self-test
if ($SelfTest) {
  # Any 48x48 texture will do; pick deterministically among the real portraits so the test runs on
  # the same image class it will judge.
  $probeNames = @('ZelenskyPortrait_48.tga', 'HromPortrait_48.tga', 'MelnykPortrait_48.tga')
  $found = @()
  foreach ($p in $probeNames) {
    $fp = Join-Path $Dir $p
    if (Test-Path $fp) { $found += $fp }
  }
  if ($found.Count -lt 2) { Write-Host 'SELFTEST ERROR: need at least 2 portrait TGAs in the texture dir'; exit 2 }
  $img = Read-Tga $found[0]

  $cases = @(
    @{ N = 'case1 identical            '; A = $img; B = $img;               Want = 'SAME'     },
    @{ N = 'case2 3 pixels changed     '; A = $img; B = (Poke-Bytes $img 3); Want = 'SAME'     },
    @{ N = 'case3 left-right flipped   '; A = $img; B = (Flip-LR $img);      Want = 'DISTINCT' },
    # case4 exists because the tool CRASHED on its first real invocation: a 48x48 emblem against a
    # 64x64 portrait threw "size mismatch" instead of comparing the declared region. A size guard
    # that has never been exercised is not a guard.
    @{ N = 'case4 48x48 vs 64x64 crop   '; A = $img; B = (Crop-Img $img 48 48); Want = 'SAME'  }
  )
  $pass = 0
  Write-Host ''
  Write-Host ("thresholds: MAD >= {0} OR r < {1}  => DISTINCT" -f $script:MadMin, $script:RMax)
  foreach ($c in $cases) {
    $m = Compare-Img $c.A $c.B
    $got = Get-Verdict $m
    $ok = ($got -eq $c.Want)
    if ($ok) { $pass++ }
    Write-Host ("[{0}] {1} mad={2,7:N3} r={3,7:N4}  want={4,-8} got={5}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $c.N, $m.Mad, $m.R, $c.Want, $got)
  }
  # The decisive case for "a check that has never failed is not a check" is INVERTED here:
  # this tool must be able to say SAME. Case 1 and 2 are that proof.
  Write-Host ''
  if ($pass -eq $cases.Count) {
    Write-Host ("SELFTEST RESULT: PASS - {0}/{1} - the check says SAME when it should and DISTINCT when it should" -f $pass, $cases.Count)
    exit 0
  }
  Write-Host ("SELFTEST RESULT: FAIL - {0}/{1}" -f $pass, $cases.Count)
  exit 1
}

# ------------------------------------------------------------------ main
$targets = @()
if ($All) {
  foreach ($p in $Pair) {
    # names may be bare leafnames; -Dir is the base directory for them (same convention as -SelfTest)
    $full = if (Test-Path $p) { $p } elseif (Test-Path (Join-Path $Dir $p)) { Join-Path $Dir $p } else { $p }
    $targets += (Read-Tga $full)
  }
} else {
  if ($Pair.Count -eq 0) { Write-Host 'usage: -SelfTest | -All -Pair p1,p2,p3 | -Pair "A|B"'; exit 2 }
}

if ($All) {
  Write-Host ("{0,-28} {1,-28} {2,8} {3,8} {4}" -f 'A', 'B', 'MAD', 'r', 'verdict')
  $verdicts = @{}
  for ($i = 0; $i -lt $targets.Count; $i++) {
    for ($j = $i + 1; $j -lt $targets.Count; $j++) {
      $m = Compare-Img $targets[$i] $targets[$j]
      $v = Get-Verdict $m
      $verdicts["$i-$j"] = $v
      Write-Host ("{0,-28} {1,-28} {2,8:N3} {3,8:N4} {4}" -f
        (Split-Path -Leaf $targets[$i].Path), (Split-Path -Leaf $targets[$j].Path), $m.Mad, $m.R, $v)
    }
  }
  $dist = @($verdicts.Values | Where-Object { $_ -eq 'DISTINCT' }).Count
  $same = @($verdicts.Values | Where-Object { $_ -eq 'SAME' }).Count
  Write-Host ''
  Write-Host ("pairs={0}  DISTINCT={1}  SAME={2}" -f $verdicts.Count, $dist, $same)
  if ($same -gt 0) {
    Write-Host 'RESULT: FAIL - at least one pair is the same picture. "Different portraits" is not proven.'
    exit 1
  }
  Write-Host 'RESULT: PASS - every pair is a different picture at the pixel level'
  exit 0
}

foreach ($spec in $Pair) {
  $parts = $spec -split '\|'
  if ($parts.Count -ne 2) { Write-Host ("bad pair spec: {0}" -f $spec); exit 2 }
  $pa = if (Test-Path $parts[0]) { $parts[0] } elseif (Test-Path (Join-Path $Dir $parts[0])) { Join-Path $Dir $parts[0] } else { $parts[0] }
  $pb = if (Test-Path $parts[1]) { $parts[1] } elseif (Test-Path (Join-Path $Dir $parts[1])) { Join-Path $Dir $parts[1] } else { $parts[1] }
  $A = Read-Tga $pa
  $B = Read-Tga $pb
  $m = Compare-Img $A $B
  $v = Get-Verdict $m
  Write-Host ("{0,-24} vs {1,-24} mad={2,8:N3} r={3,8:N4}  {4}" -f
    (Split-Path -Leaf $parts[0]), (Split-Path -Leaf $parts[1]), $m.Mad, $m.R, $v)
}
