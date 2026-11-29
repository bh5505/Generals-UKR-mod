# FindStarDevices.ps1  (v4 - census, MappedImage-cell based)
#
# WHY THIS EXISTS (2026-11-29):
#   The Soviet star was reported on ukr_cb_logo.tga and ukr_ui_factionpage.tga. An in-match
#   capture then showed a WHITE star in the Command Bar, and it was NOT those two files - it
#   was the General-button cells of ukr_cb_small.tga, a third carrier nobody had flagged.
#   A "fix the two named files" pass would have shipped with the star still on screen.
#   So the census is the deliverable, not the fix. A fix without a census is a guess.
#
# DESIGN HISTORY - read this before "improving" the detector:
#   v1  bbox aspect + fill ratio. Failed its own self-test: missed all four real stars and
#       fired on an envelope, a gear and a chevron. Discarded.
#   v2  radial harmonic, but cast rays with no `py` bounds check. Off-image rows read as
#       "not in mask", the profile went asymmetric, energy landed in k=2, and it missed a
#       star it had drawn itself. The injected-input self-test caught it. Fixed.
#   v3  harmonic detector over whole-image connected components. Mathematically correct
#       (passes synthetic star vs disc) but the MASK was wrong: in these atlases a gilded
#       star sits on a gilded bezel, so star+frame merge into one blob. Measured on
#       ukr_cb_small.tga: the General-enable star merged with its gold frame into a single
#       61x24 component whose spectrum peaked at k=4, not k=5.
#   v4  THIS FILE. Do not segment the whole image. The atlas is a grid, and the grid is
#       authoritative: every cell that can reach a screen is declared as a MappedImage with
#       an explicit Coords rect. So the census walks the MappedImages, insets each rect to
#       drop the bezel, and asks one question per cell: is there a 5-fold device here?
#       That is both more accurate and more honest - the unit of the census is "a thing the
#       game can draw", not "a blob I found in a bitmap".
#
# DETECTOR (unchanged maths from v2, now applied per cell)
#   Take the bright/gold pixels in the cell, cast N rays from their centroid, record the
#   furthest in-mask distance per ray, take the angular spectrum:
#     disc -> no harmonic dominates   chevron/triangle -> k=2/k=3
#     gear -> k>=7   envelope -> k=2/k=4   STAR -> k=5 dominant and >= 9% of mean radius
param(
  [string]$Root = 'C:\Users\libby\Default Project',
  [string]$TextureDir = '',
  [string]$IniPath = '',
  [string]$File = '',
  [switch]$SelfTest,
  [switch]$Csv
)
$ErrorActionPreference = 'Stop'
if (-not $TextureDir) { $TextureDir = Join-Path $Root 'mod\uk\Art\Textures' }
if (-not $IniPath) {
  $IniPath = Join-Path $Root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
}
$script:N_ANGLES = 144

function TgaInfo([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  if ($b.Length -lt 18) { return $null }
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  if ($w -le 0 -or $h -le 0 -or [int]$b[16] -ne 32 -or [int]$b[2] -ne 2) { return $null }
  @{ B = $b; W = $w; H = $h; Off = (18 + [int]$b[0]); Top = [bool]([int]$b[17] -band 0x20) }
}

# Bright-neutral (white/silver) or gold/brass = the paints a star device uses.
# The gold bound is deliberately loose at the bottom: the General-enable star is DARK BRASS
# on a dark plate (measured r~120 g~100 b~60, only ~90 px above the bright threshold). A
# strict gold cut missed it entirely and the cell scored k=7 on sparse noise.
# Blue-grey plate (b > r) and neutral greys (r == g == b) are still excluded by the
# (r - b) >= 30 test, which is why the loosening does not buy false positives.
function IsDevicePixel([int]$r, [int]$g, [int]$b) {
  $mx = [Math]::Max($r, [Math]::Max($g, $b))
  $mn = [Math]::Min($r, [Math]::Min($g, $b))
  if ($mx -ge 150 -and ($mx - $mn) -le 46) { return $true }
  if ($r -ge 85 -and $g -ge 62 -and $b -le 150 -and ($r - $b) -ge 30 -and $g -ge ($b - 6)) { return $true }
  return $false
}

# 5-fold test on ONE cell rect (already inset past the bezel).
function Get-CellStarScore($t, [int]$X0, [int]$Y0, [int]$CW, [int]$CH) {
  $W = $t.W; $H = $t.H; $off = $t.Off; $bb = $t.B; $top = $t.Top
  $m = New-Object 'bool[]' ($CW * $CH)
  $sr = 0.0; $sg = 0.0; $sb = 0.0; $devPx = 0
  for ($y = 0; $y -lt $CH; $y++) {
    $gy = $Y0 + $y; if ($gy -lt 0 -or $gy -ge $H) { continue }
    $row = if ($top) { $gy } else { $H - 1 - $gy }
    for ($x = 0; $x -lt $CW; $x++) {
      $gx = $X0 + $x; if ($gx -lt 0 -or $gx -ge $W) { continue }
      $o = $off + ($row * $W + $gx) * 4
      if ($bb[$o + 3] -lt 40) { continue }
      $r = [int]$bb[$o + 2]; $g = [int]$bb[$o + 1]; $b2 = [int]$bb[$o]
      if (IsDevicePixel $r $g $b2) {
        $m[$y * $CW + $x] = $true
        $sr += $r; $sg += $g; $sb += $b2; $devPx++
      }
    }
  }
  if ($devPx -lt 60) { return $null }

  # ERODE THE CELL BORDER. A cell's plate/frame/bezel is gold or silver too, and it is
  # attached to the cell edge. Scoring "all device pixels in the cell" therefore merges the
  # star with its frame; the frame's four straight sides add k=2/k=4 energy and bury the
  # 5-fold signal. (Measured on UkrCB_General: it swung between k=3 and k=5 purely on how
  # much frame leaked in.) Clearing the outermost 2 px disconnects any border-welded frame
  # while leaving a centred glyph whole.
  for ($y = 0; $y -lt $CH; $y++) {
    for ($x = 0; $x -lt $CW; $x++) {
      if ($x -lt 2 -or $y -lt 2 -or $x -ge ($CW - 2) -or $y -ge ($CH - 2)) { $m[$y * $CW + $x] = $false }
    }
  }

  # MORPHOLOGICAL CLOSE (dilate then erode). Necessary, not cosmetic: the General-enable
  # device is DARK BRASS on a dark plate, so the colour threshold shatters it into a dozen
  # fragments (measured: 238 device px in a star that is really ~350). A shattered glyph
  # gives a jagged radial profile whose spectrum peaks anywhere but k=5, and the census then
  # reports "no star" on a cell that visibly IS one. Closing reconnects the glyph so the
  # shape - not the threshold - decides. 3x3, one pass.
  $dil = New-Object 'bool[]' ($CW * $CH)
  for ($y = 0; $y -lt $CH; $y++) {
    for ($x = 0; $x -lt $CW; $x++) {
      if (-not $m[$y * $CW + $x]) { continue }
      for ($dy = -1; $dy -le 1; $dy++) {
        $yy = $y + $dy; if ($yy -lt 0 -or $yy -ge $CH) { continue }
        for ($dx = -1; $dx -le 1; $dx++) {
          $xx = $x + $dx; if ($xx -lt 0 -or $xx -ge $CW) { continue }
          $dil[$yy * $CW + $xx] = $true
        }
      }
    }
  }
  $m = $dil
  # close the border back off so a dilated frame cannot re-attach
  for ($y = 0; $y -lt $CH; $y++) {
    for ($x = 0; $x -lt $CW; $x++) {
      if ($x -lt 2 -or $y -lt 2 -or $x -ge ($CW - 2) -or $y -ge ($CH - 2)) { $m[$y * $CW + $x] = $false }
    }
  }

  # largest surviving interior component = the device body
  $seen = New-Object 'bool[]' ($CW * $CH)
  $bestComp = $null; $bestCnt = 0
  for ($sy = 0; $sy -lt $CH; $sy++) {
    for ($sx = 0; $sx -lt $CW; $sx++) {
      $si = $sy * $CW + $sx
      if (-not $m[$si] -or $seen[$si]) { continue }
      $q = New-Object System.Collections.Generic.Queue[int]; $q.Enqueue($si); $seen[$si] = $true
      $cnt = 0; $cX0 = $CW; $cX1 = -1; $cY0 = $CH; $cY1 = -1
      while ($q.Count -gt 0) {
        $ci = $q.Dequeue(); $cnt++
        $cyy = [int][Math]::Floor($ci / $CW); $cxx = $ci - $cyy * $CW
        if ($cxx -lt $cX0) { $cX0 = $cxx }; if ($cxx -gt $cX1) { $cX1 = $cxx }
        if ($cyy -lt $cY0) { $cY0 = $cyy }; if ($cyy -gt $cY1) { $cY1 = $cyy }
        $nxL = $cxx - 1; $nxR = $cxx + 1; $nyU = $cyy - 1; $nyD = $cyy + 1
        $nbs = New-Object System.Collections.Generic.List[int]
        if ($nxL -ge 0) { $nbs.Add($cyy * $CW + $nxL) }
        if ($nxR -lt $CW) { $nbs.Add($cyy * $CW + $nxR) }
        if ($nyU -ge 0) { $nbs.Add($nyU * $CW + $cxx) }
        if ($nyD -lt $CH) { $nbs.Add($nyD * $CW + $cxx) }
        foreach ($ni in $nbs) { if ($m[$ni] -and -not $seen[$ni]) { $seen[$ni] = $true; $q.Enqueue($ni) } }
      }
      if ($cnt -gt $bestCnt) { $bestCnt = $cnt; $bestComp = @{ X0 = $cX0; X1 = $cX1; Y0 = $cY0; Y1 = $cY1 } }
    }
  }
  if (-not $bestComp -or $bestCnt -lt 55) { return $null }
  $interiorPx = $bestCnt

  $cs2 = 0.0; $cg2 = 0.0; $cb2 = 0.0
  for ($y = $bestComp.Y0; $y -le $bestComp.Y1; $y++) {
    for ($x = $bestComp.X0; $x -le $bestComp.X1; $x++) {
      if (-not $m[$y * $CW + $x]) { continue }
      $gx2 = $X0 + $x; $gy2 = $Y0 + $y
      $rrow = if ($top) { $gy2 } else { $H - 1 - $gy2 }
      $oo = $off + ($rrow * $W + $gx2) * 4
      $cs2 += [int]$bb[$oo + 2]; $cg2 += [int]$bb[$oo + 1]; $cb2 += [int]$bb[$oo]
    }
  }
  $meanCol = ('#{0:X2}{1:X2}{2:X2}' -f [int]($cs2 / $interiorPx), [int]($cg2 / $interiorPx), [int]($cb2 / $interiorPx))

  # centroid of the chosen interior body
  $cx = 0.0; $cy = 0.0; $cn = 0
  for ($y = $bestComp.Y0; $y -le $bestComp.Y1; $y++) {
    for ($x = $bestComp.X0; $x -le $bestComp.X1; $x++) {
      if ($m[$y * $CW + $x]) { $cx += $x; $cy += $y; $cn++ }
    }
  }
  if ($cn -eq 0) { return $null }
  $cx = $cx / $cn; $cy = $cy / $cn

  # NOTE: $nAngles, not $N. PowerShell variable names are case-insensitive, so $N and the
  # $devPx counter would be the same variable and the reported pixel count would silently
  # become 144 (the angle count). That exact collision has now bitten this file twice.
  $nAngles = $script:N_ANGLES
  $prof = New-Object 'double[]' $nAngles
  $maxR = [Math]::Sqrt([double]$CW * $CW + [double]$CH * $CH)
  for ($i = 0; $i -lt $nAngles; $i++) {
    $th = 2.0 * [Math]::PI * $i / $nAngles
    $cs = [Math]::Cos($th); $sn = [Math]::Sin($th)
    $far = 0.0
    for ($rr = 0.5; $rr -le $maxR; $rr += 0.45) {
      $px = [int][Math]::Round($cx + $cs * $rr)
      $py = [int][Math]::Round($cy + $sn * $rr)
      # BOTH axes bounds-checked - see v2 note in the header.
      if ($px -lt 0 -or $px -ge $CW -or $py -lt 0 -or $py -ge $CH) { break }
      # Stay inside the CHOSEN BODY's bbox. Rays that wander onto a neighbouring bezel or a
      # second glyph would add their own harmonics and bury the 5-fold signal.
      if ($px -lt $bestComp.X0 -or $px -gt $bestComp.X1 -or $py -lt $bestComp.Y0 -or $py -gt $bestComp.Y1) { break }
      if ($m[$py * $CW + $px]) { $far = $rr }
    }
    $prof[$i] = $far
  }
  $meanR = ($prof | Measure-Object -Average).Average
  if ($meanR -lt 1.0) { return $null }
  # $harm not $h: PowerShell variable names are case-insensitive and $h would collide.
  $harm = @{}
  for ($k = 2; $k -le 12; $k++) {
    $re = 0.0; $im = 0.0
    for ($i = 0; $i -lt $nAngles; $i++) {
      $a = 2.0 * [Math]::PI * $k * $i / $nAngles
      $re += $prof[$i] * [Math]::Cos($a)
      $im += $prof[$i] * [Math]::Sin($a)
    }
    $harm[$k] = ([Math]::Sqrt($re * $re + $im * $im)) / $nAngles
  }
  $best = 2; $bestV = -1.0
  foreach ($k in 2..12) { if ($harm[$k] -gt $bestV) { $bestV = $harm[$k]; $best = $k } }
  return @{ DevPx = $devPx; MeanCol = $meanCol; MeanR = $meanR; H5 = $harm[5]; Best = $best
            Star = (($best -eq 5) -and ($harm[5] -ge 0.09 * $meanR)) }
}

# ---- parse MappedImages: name -> texture + coords ----
function Read-MappedImages([string]$path) {
  $lines = [IO.File]::ReadAllLines($path)
  $res = New-Object System.Collections.ArrayList
  $i = 0
  while ($i -lt $lines.Count) {
    if ($lines[$i] -match '^\s*MappedImage\s+(\S+)\s*$') {
      $nm = $Matches[1]
      $tex = $null; $co = $null
      $j = $i + 1
      while ($j -lt $lines.Count -and $lines[$j] -notmatch '^\s*End\s*$') {
        if ($lines[$j] -match '^\s*Texture\s*=\s*(\S+)') { $tex = $Matches[1] }
        if ($lines[$j] -match '^\s*Coords\s*=\s*(.+)$') { $co = $Matches[1].Trim() }
        $j++
      }
      if ($tex -and $co) {
        $l = $null; $t = $null; $r = $null; $b2 = $null
        foreach ($part in ($co -split '\s+')) {
          if ($part -match '^Left:(-?\d+)') { $l = [int]$Matches[1] }
          elseif ($part -match '^Top:(-?\d+)') { $t = [int]$Matches[1] }
          elseif ($part -match '^Right:(-?\d+)') { $r = [int]$Matches[1] }
          elseif ($part -match '^Bottom:(-?\d+)') { $b2 = [int]$Matches[1] }
        }
        if ($null -ne $l -and $null -ne $t -and $null -ne $r -and $null -ne $b2) {
          [void]$res.Add([PSCustomObject]@{ Name = $nm; Texture = $tex; L = $l; T = $t; R = $r; B = $b2 })
        }
      }
      $i = $j
    }
    $i++
  }
  return $res
}

$INSET = 3       # px dropped off each side of a cell to clear the bezel.  # v5: was a flat 7, which clipped a 30px-tall button row down to 16px and cut the General-enable star in half. Small cells need a small inset; the harmonic test is scale-free so it does not need a big margin.

# ---------------- self test ----------------
if ($SelfTest) {
  Write-Output '=== SELF TEST: cell-based star census (v4) ==='
  $fails = 0

  # 1. INJECTED INPUT: synthetic star and synthetic disc must be separated by the maths.
  function Synth($isStar) {
    $sw = 60; $sh = 30
    $b2 = New-Object 'byte[]' (18 + $sw * $sh * 4)
    $b2[2] = 2; $b2[12] = [byte]$sw; $b2[13] = 0; $b2[14] = [byte]$sh; $b2[15] = 0
    $b2[16] = 32; $b2[17] = 0x20
    $cx = 30.0; $cy = 15.0
    for ($y = 0; $y -lt $sh; $y++) {
      for ($x = 0; $x -lt $sw; $x++) {
        $dx = $x - $cx; $dy = $y - $cy
        $rr2 = [Math]::Sqrt($dx * $dx + $dy * $dy)
        $th = [Math]::Atan2($dy, $dx)
        $inside = if ($isStar) { $rr2 -le (7.0 + 3.4 * [Math]::Cos(5.0 * $th)) } else { $rr2 -le 8.0 }
        $o = 18 + ($y * $sw + $x) * 4
        if ($inside) { $b2[$o] = 240; $b2[$o + 1] = 240; $b2[$o + 2] = 240 }
        $b2[$o + 3] = 255
      }
    }
    $tmp = Join-Path $env:TEMP ('starprobe_' + [guid]::NewGuid().ToString('N') + '.tga')
    [IO.File]::WriteAllBytes($tmp, $b2)
    return $tmp
  }
  foreach ($case in @(@{N = 'synthetic 5-point star'; Star = $true }, @{N = 'synthetic disc'; Star = $false })) {
    $fp = Synth $case.Star
    $t = TgaInfo $fp
    $sc = Get-CellStarScore $t 0 0 60 30
    Remove-Item $fp -Force
    if ($sc -and $sc.Star -eq $case.Star) { Write-Output ("  PASS  injected {0} -> correct (best k={1})" -f $case.N, $sc.Best) }
    else { Write-Output ("  FAIL  injected {0} -> wrong (best k={1})" -f $case.N, $(if ($sc) { $sc.Best } else { 'n/a' })); $fails++ }
  }

  # 2. REAL DATA POSITIVES: the three General cells that carry a star.
  $mi = Read-MappedImages $IniPath
  $smFile = Join-Path $TextureDir 'ukr_cb_small.tga'
  $t = TgaInfo $smFile
  $positives = $mi | Where-Object { $_.Texture -eq 'ukr_cb_small.tga' -and $_.Name -match '^UkrCB_General(_H|_P)?$' }
  foreach ($m in $positives) {
    $sc = Get-CellStarScore $t ($m.L + $INSET) ($m.T + $INSET) ($m.R - $m.L + 1 - 2 * $INSET) ($m.B - $m.T + 1 - 2 * $INSET)
    if ($sc -and $sc.Star) { Write-Output ("  PASS  star found in {0} (best k={1})" -f $m.Name, $sc.Best) }
    else { Write-Output ("  FAIL  MISSED star in {0} (best k={1})" -f $m.Name, $(if ($sc) { $sc.Best } else { 'n/a' })); $fails++ }
  }

  # 3. REAL DATA NEGATIVES: gear, envelope, chevron cells must not fire.
  foreach ($nm in @('UkrCB_Options', 'UkrCB_Chat', 'UkrCB_MinMax')) {
    $m = $mi | Where-Object { $_.Name -eq $nm } | Select-Object -First 1
    if (-not $m) { continue }
    $tf = TgaInfo (Join-Path $TextureDir $m.Texture)
    if (-not $tf) { continue }
    $sc = Get-CellStarScore $tf ($m.L + $INSET) ($m.T + $INSET) ($m.R - $m.L + 1 - 2 * $INSET) ($m.B - $m.T + 1 - 2 * $INSET)
    $isStar = ($sc -and $sc.Star)
    if (-not $isStar) { Write-Output ("  PASS  no star in {0}" -f $m.Name) }
    else { Write-Output ("  FAIL  false positive in {0} (best k={1})" -f $m.Name, $sc.Best); $fails++ }
  }

  Write-Output ''
  if ($fails -eq 0) { Write-Output 'SELF TEST: PASS' } else { Write-Output "SELF TEST: FAIL ($fails)" }
  Write-Output ''
}

# ---------------- census ----------------
$mi = Read-MappedImages $IniPath
$byTex = @{}
foreach ($m in $mi) {
  $key = $m.Texture.ToLower()
  if (-not $byTex.ContainsKey($key)) { $byTex[$key] = New-Object System.Collections.ArrayList }
  [void]$byTex[$key].Add($m)
}
if ($File) {
  $texKeys = @((Split-Path $File -Leaf).ToLower())
} else {
  $texKeys = @($byTex.Keys | Sort-Object)
}
Write-Output ("Census over {0} textures referenced by {1} MappedImage cells" -f $texKeys.Count, $mi.Count)
$hits = New-Object System.Collections.ArrayList
$scanned = 0
foreach ($k in $texKeys) {
  if (-not $byTex.ContainsKey($k)) { continue }
  $path = Join-Path $TextureDir $k
  if (-not (Test-Path $path)) { continue }
  $t = TgaInfo $path
  if (-not $t) { continue }
  if ($t.W * $t.H * 4 + 18 -ne (Get-Item $path).Length) { }
  foreach ($m in $byTex[$k]) {
    $cw = $m.R - $m.L + 1 - 2 * $INSET
    $ch = $m.B - $m.T + 1 - 2 * $INSET
    if ($cw -lt 8 -or $ch -lt 8) { continue }
    $scanned++
    $sc = Get-CellStarScore $t ($m.L + $INSET) ($m.T + $INSET) $cw $ch
    if ($sc -and $sc.Star) {
      [void]$hits.Add([PSCustomObject]@{
          Texture = $k; MappedImage = $m.Name; X0 = $m.L; Y0 = $m.T
          RW = ($m.R - $m.L + 1); RH = ($m.B - $m.T + 1)
          DevPx = $sc.N; Col = $sc.MeanCol; Best = $sc.Best })
    }
  }
}
Write-Output ("cells scanned: {0}" -f $scanned)
Write-Output ''
if ($hits.Count -eq 0) { Write-Output 'NO STAR DEVICES FOUND' }
else {
  Write-Output ("STAR DEVICES: {0} cell(s) across {1} texture file(s)" -f $hits.Count, ($hits | Select-Object -ExpandProperty Texture -Unique).Count)
  Write-Output ''
  if ($Csv) { $hits | Sort-Object Texture, Y0, X0 | ConvertTo-Csv -NoTypeInformation }
  else { $hits | Sort-Object Texture, Y0, X0 | Format-Table Texture, MappedImage, X0, Y0, RW, RH, DevPx, Col, Best -AutoSize | Out-String -Width 200 }
}

