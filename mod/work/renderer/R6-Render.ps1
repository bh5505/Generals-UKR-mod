# R6-Render.ps1 - Round 6 renderer-vs-generator comparison.
# Writes ONLY into mod\work\renderer\.  Never touches mod\uk.
#
#   powershell -File mod\work\renderer\R6-Render.ps1 -SelfTest
#   powershell -File mod\work\renderer\R6-Render.ps1
#
# Outputs (all under mod\work\renderer\):
#   out\<cell>_120.tga     120x96  native portrait/cameo size
#   out\<cell>_60.tga       60x48  native command-button size
#   out\preview\<cell>_*.png       4x nearest-neighbour blowups of the DELIVERED pixels
#   hashes.csv             sha256 per cell at both sizes (distinctness proof)
#   stats.csv              faces / colours / luminance / coverage / silhouette bbox
param(
  [switch]$SelfTest,
  [double]$TargetLum = 132.0,
  [double]$TargetSat = 0.30
)
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
Add-Type -AssemblyName System.Drawing

$OutDir = Join-Path $root 'mod\work\renderer\out'
$PrevDir = Join-Path $OutDir 'preview'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
New-Item -ItemType Directory -Force -Path $PrevDir | Out-Null

$w3dDir = Join-Path $root 'mod\uk\Art\W3D'
$texDir = Join-Path $root 'mod\uk\Art\Textures'

# Per-category lighting, takenunchanged from the R04 measured set (do not re-derive).
$script:Light = @{
  vehicle  = @{ amb=0.62; key=0.88; fill=0.34; base=126; rim=0.62 }
  infantry = @{ amb=0.80; key=0.82; fill=0.44; base=165; rim=0.50 }
  air      = @{ amb=0.72; key=0.90; fill=0.40; base=150; rim=0.62 }
  building = @{ amb=0.66; key=0.86; fill=0.36; base=132; rim=0.48 }
}

# cell | model | cat | az | el | fill | hide | piv | pose | note
# Identical camera + rig per family. Azimuth is the only per-subject variable, and only when
# two subjects would otherwise be silhouette-identical.
$script:Subjects = @(
  @{ cell='T64';        model='UKRL1TANK.w3d'; cat='vehicle';  az=240; el=28; fill=0.88; hide=''; piv=''; pose='' }
  @{ cell='T72';        model='UKRL2TANK.w3d'; cat='vehicle';  az=205; el=28; fill=0.88; hide='UKRL2TANK.L2MISSLERACK01'; piv=''; pose='' }
  @{ cell='Abrams';     model='UKRE1LEO.w3d';  cat='vehicle';  az=205; el=28; fill=0.88; hide=''; piv=''; pose='' }
  @{ cell='TrophyTank'; model='UKRM1MAR.w3d';  cat='vehicle';  az=205; el=28; fill=0.88; hide='UKRM1MAR.M1TURRETUP01 UKRM1MAR.M1TURRETUP02 UKRM1MAR.M1BARRELFX01'; piv=''; pose='' }
  @{ cell='Pickup';     model='UKRV1TECH.w3d'; cat='vehicle';  az=205; el=28; fill=0.88; hide=''; piv=''; pose='' }
  @{ cell='Shilka';     model='UKRQ1QUAD.w3d'; cat='vehicle';  az=205; el=28; fill=0.88; hide='UKRQ1QUAD.Q1TURRETUP01 UKRQ1QUAD.Q1TURRETUP02 UKRQ1QUAD.Q1BARRELFX01 UKRQ1QUAD.Q1BARRELFX02 UKRQ1QUAD.Q1BARRELFX03 UKRQ1QUAD.Q1BARRELFX04'; piv=''; pose='' }
  @{ cell='CmdCenter';  model='UkrCmdHQ.w3d';  cat='building'; az=205; el=24; fill=0.86; hide=''; piv=''; pose='' }
  @{ cell='Palace';     model='UKRP1PAL.w3d';  cat='building'; az=205; el=24; fill=0.86; hide=''; piv=''; pose='' }
  @{ cell='Rebel';      model='UKRI1REBEL.w3d';cat='infantry'; az=210; el=12; fill=0.94; hide=''; piv=''; pose='UIRGRD_ATA' }
  @{ cell='MilBomber';  model='UKRI4TERR.w3d'; cat='infantry'; az=210; el=12; fill=0.94; hide=''; piv=''; pose='' }
  @{ cell='Mig';        model='UKRJ1MIG.w3d';  cat='air';      az=200; el=26; fill=0.94; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; piv=''; pose='' }
  @{ cell='ScoutDrone'; model='UKRC4SCOUT.w3d';cat='air';      az=200; el=26; fill=0.94; hide=''; piv=''; pose='' }
)

function Get-Seed([string]$id) {
  $a = [int64]2166136261
  foreach ($b in [Text.Encoding]::ASCII.GetBytes($id)) { $a = (($a -bxor $b) * 16777619) -band 0x7FFFFFFF }
  return [double](($a % 9973) / 9973.0) * 12.0
}
function Save-PngFromRgba([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $n = $w * $h * 4
  $bgra = New-Object byte[] $n
  for ($i = 0; $i -lt $n; $i += 4) { $bgra[$i]=$px[$i+2]; $bgra[$i+1]=$px[$i+1]; $bgra[$i+2]=$px[$i]; $bgra[$i+3]=255 }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $n)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
function Get-HashBytes([byte[]]$px) {
  $sha = [System.Security.Cryptography.SHA256]::Create()
  $h = $sha.ComputeHash($px)
  $sha.Dispose()
  return (-join ($h | ForEach-Object { $_.ToString('x2') }))
}

# Grade: gamma-lift to the retail mean luminance, S-curve contrast, saturation toward target,
# highlight soft-cap. Lifted verbatim from tools\B07-RenderAll.ps1 so the comparison is
# like-for-like against the set that actually shipped.
function Invoke-Grade {
  param([byte[]]$Px, [double]$TargetLum, [double]$TargetSat, [double]$Contrast = 1.22)
  $n = [int]($Px.Length / 4)
  $lumSum = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $lumSum += (0.299 * $Px[$o] + 0.587 * $Px[$o + 1] + 0.114 * $Px[$o + 2])
  }
  $meanLum = $lumSum / $n
  if ($meanLum -lt 1.0) { $meanLum = 1.0 }
  $gamma = [Math]::Log($TargetLum / 255.0) / [Math]::Log($meanLum / 255.0)
  if ($gamma -lt 0.55) { $gamma = 0.55 }
  if ($gamma -gt 3.0) { $gamma = 3.0 }
  $lut = New-Object byte[] 256
  for ($v = 0; $v -lt 256; $v++) {
    $x = [Math]::Pow($v / 255.0, $gamma)
    $x = 0.5 + ($x - 0.5) * $Contrast
    if ($x -lt 0.0) { $x = 0.0 }
    $y = $x * 255.0
    if ($y -gt 200.0) { $y = 200.0 + ($y - 200.0) * 0.15 }
    if ($y -gt 255.0) { $y = 255.0 }
    $lut[$v] = [byte][Math]::Round($y)
  }
  $satSum = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $r2 = $lut[$Px[$o]]; $g2 = $lut[$Px[$o + 1]]; $b2 = $lut[$Px[$o + 2]]
    $mx = $r2; if ($g2 -gt $mx) { $mx = $g2 }; if ($b2 -gt $mx) { $mx = $b2 }
    $mn = $r2; if ($g2 -lt $mn) { $mn = $g2 }; if ($b2 -lt $mn) { $mn = $b2 }
    if ($mx -gt 0) { $satSum += ($mx - $mn) / $mx }
  }
  $meanSat = $satSum / $n
  $satK = 1.0
  if ($meanSat -gt 0.001) { $satK = $TargetSat / $meanSat }
  if ($satK -gt 1.5) { $satK = 1.5 }
  if ($satK -lt 0.6) { $satK = 0.6 }
  $out = New-Object byte[] $Px.Length
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $r2 = [double]$lut[$Px[$o]]; $g2 = [double]$lut[$Px[$o + 1]]; $b2 = [double]$lut[$Px[$o + 2]]
    $l = 0.299 * $r2 + 0.587 * $g2 + 0.114 * $b2
    $rr = $l + $satK * ($r2 - $l); $gg = $l + $satK * ($g2 - $l); $bb = $l + $satK * ($b2 - $l)
    if ($rr -lt 0) { $rr = 0 }; if ($rr -gt 255) { $rr = 255 }
    if ($gg -lt 0) { $gg = 0 }; if ($gg -gt 255) { $gg = 255 }
    if ($bb -lt 0) { $bb = 0 }; if ($bb -gt 255) { $bb = 255 }
    $out[$o] = [byte][Math]::Round($rr); $out[$o + 1] = [byte][Math]::Round($gg); $out[$o + 2] = [byte][Math]::Round($bb)
    $out[$o + 3] = 255
  }
  return $out
}

# Mean luminance / saturation / Sobel edge on a delivered cell.
function Get-CellStats2 {
  param([byte[]]$Px, [int]$W, [int]$H)
  $lum = New-Object double[] ($W * $H)
  $satSum = 0.0
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $o = (($y * $W) + $x) * 4
      $r2 = $Px[$o]; $g2 = $Px[$o + 1]; $b2 = $Px[$o + 2]
      $lum[$y * $W + $x] = 0.299 * $r2 + 0.587 * $g2 + 0.114 * $b2
      $mx = $r2; if ($g2 -gt $mx) { $mx = $g2 }; if ($b2 -gt $mx) { $mx = $b2 }
      $mn = $r2; if ($g2 -lt $mn) { $mn = $g2 }; if ($b2 -lt $mn) { $mn = $b2 }
      if ($mx -gt 0) { $satSum += ($mx - $mn) / $mx }
    }
  }
  $lumSum = 0.0
  foreach ($l in $lum) { $lumSum += $l }
  $edgeSum = 0.0; $edgeN = 0
  for ($y = 1; $y -lt $H - 1; $y++) {
    for ($x = 1; $x -lt $W - 1; $x++) {
      $gx = -$lum[($y-1)*$W + $x-1] - 2*$lum[$y*$W + $x-1] - $lum[($y+1)*$W + $x-1] + $lum[($y-1)*$W + $x+1] + 2*$lum[$y*$W + $x+1] + $lum[($y+1)*$W + $x+1]
      $gy = -$lum[($y-1)*$W + $x-1] - 2*$lum[($y-1)*$W + $x] - $lum[($y-1)*$W + $x+1] + $lum[($y+1)*$W + $x-1] + 2*$lum[($y+1)*$W + $x] + $lum[($y+1)*$W + $x+1]
      $edgeSum += [Math]::Sqrt($gx * $gx + $gy * $gy)
      $edgeN++
    }
  }
  return @{ lum = ($lumSum / ($W * $H)); sat = ($satSum / ($W * $H)); edge = ($edgeSum / $edgeN) }
}

# Render one subject to a 480x384 buffer, then integer-downsample to the delivered sizes.
function Invoke-Subject($it, [int]$RW, [int]$RH) {
  $lg = $script:Light[$it.cat]
  return Invoke-W3DRender -Model (Join-Path $w3dDir $it.model) -TexDir $texDir `
      -Hide $it.hide -Pose $it.pose -PivotRot $it.piv `
      -W $RW -H $RH -Az $it.az -El $it.el -Fill $it.fill -Horizon 0.55 `
      -Amb $lg.amb -Key $lg.key -FillL $lg.fill -Cap 255 -Sharpen 0.0 -Outline 1 `
      -Scene dusk -Rim $lg.rim -SceneSeed (Get-Seed $it.cell) -Focal 8.0 -Smooth 1 `
      -BgTone 1 -GroundBlur 0.65 -Bands 4 -UpBias 0.55 -SpecK 0.30 -Desat 0.35 -BaseVal $lg.base
}

# ---- SelfTest ------------------------------------------------------------------------------
# A known model must produce non-empty, non-uniform output, and a broken input must be detected.
if ($SelfTest) {
  Write-Host '=== R6-Render -SelfTest ==='
  $fail = 0
  $pass = 0

  $known = $script:Subjects | Where-Object { $_.cell -eq 'T64' }
  $r = Invoke-Subject $known 480 384
  $uniq = New-Object 'System.Collections.Generic.HashSet[string]'
  for ($i = 0; $i -lt ($r.W * $r.H); $i++) {
    $o = $i * 4
    [void]$uniq.Add(('{0},{1},{2}' -f $r.Px[$o], $r.Px[$o+1], $r.Px[$o+2]))
  }
  $c1 = ($r.Px.Length -gt 0) -and ($r.Faces -gt 50) -and ($uniq.Count -ge 64)
  Write-Host ('  case1 known model T64 : px={0} faces={1} distinct-colours={2} -> {3}' -f $r.Px.Length, $r.Faces, $uniq.Count, $(if($c1){'PASS'}else{'FAIL'}))
  if ($c1) { $pass++ } else { $fail++ }

  # non-uniform row check: the top row and bottom row must not be identical (flat fill bug)
  $rowEq = $true
  for ($x = 0; $x -lt $r.W; $x++) {
    $t = $x * 4
    $b = (($r.H - 1) * $r.W + $x) * 4
    if ($r.Px[$t] -ne $r.Px[$b]) { $rowEq = $false; break }
  }
  Write-Host ('  case2 rows differ     : {0} -> {1}' -f (-not $rowEq), $(if(-not $rowEq){'PASS'}else{'FAIL'}))
  if (-not $rowEq) { $pass++ } else { $fail++ }

  # silhouette coverage must be a plausible fraction - catches "renders nothing but background"
  $mask = Invoke-W3DRender -Model (Join-Path $w3dDir 'UKRL1TANK.w3d') -TexDir $texDir `
      -W 480 -H 384 -Az 240 -El 28 -Fill 0.88 -Mask 1 -BgTone 1
  $cov = 0
  for ($i = 0; $i -lt ($mask.W * $mask.H); $i++) { if ($mask.Px[$i * 4] -gt 127) { $cov++ } }
  $covF = $cov / [double]($mask.W * $mask.H)
  $c3 = ($covF -gt 0.05) -and ($covF -lt 0.80)
  Write-Host ('  case3 silhouette cover: {0:P1} -> {1}' -f $covF, $(if($c3){'PASS'}else{'FAIL'}))
  if ($c3) { $pass++ } else { $fail++ }

  # broken input MUST be caught (never silently produce a blank-but-green cell)
  $badCaught = $false
  try {
    $rb = Invoke-W3DRender -Model (Join-Path $w3dDir 'NO_SUCH_MODEL.w3d') -TexDir $texDir -W 480 -H 384
    if ($rb.Px.Length -eq 0 -or $rb.Faces -lt 50) { $badCaught = $true }
  } catch { $badCaught = $true }
  Write-Host ('  case4 broken input    : caught={0} -> {1}' -f $badCaught, $(if($badCaught){'PASS'}else{'FAIL'}))
  if ($badCaught) { $pass++ } else { $fail++ }

  # every declared model must resolve on disk and yield geometry
  $prob = @()
  foreach ($it in $script:Subjects) {
    $mp = Join-Path $w3dDir $it.model
    if (-not (Test-Path $mp)) { $prob += ($it.cell + ': model missing ' + $it.model); continue }
    $rr = Invoke-Subject $it 240 192
    if ($rr.Faces -lt 30) { $prob += ($it.cell + ': only ' + $rr.Faces + ' faces') }
    if ($rr.Notes -match 'pivot-not-found|pose-not-found') { $prob += ($it.cell + ': ' + $rr.Notes) }
    if ($rr.TexturesMissing -gt 0) { $prob += ($it.cell + ': ' + $rr.TexturesMissing + ' missing textures') }
  }
  Write-Host ('  case5 all subjects    : {0} problem(s) -> {1}' -f $prob.Count, $(if($prob.Count -eq 0){'PASS'}else{'FAIL'}))
  foreach ($p in $prob) { Write-Host ('      ' + $p) }
  if ($prob.Count -eq 0) { $pass++ } else { $fail++ }

  Write-Host ''
  if ($fail -eq 0) { Write-Host ('RESULT: PASS (' + $pass + '/5)'); exit 0 }
  Write-Host ('RESULT: FAIL (' + $fail + ' of 5)'); exit 1
}

# ---- Production pass -----------------------------------------------------------------------
$RW = 480; $RH = 384
$stats = @()
$hashes = @()
$ok = 0
foreach ($it in $script:Subjects) {
  $r = Invoke-Subject $it $RW $RH
  if ($r.Px.Length -eq 0 -or $r.Faces -lt 30) { Write-Host ('SKIP ' + $it.cell + ' (no geometry)'); continue }
  $p240 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, $RW, $RH)
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)
  $p60  = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)

  # grade every delivered size toward the retail target, exactly as the shipped pass did
  $g120 = Invoke-Grade -Px $p120 -TargetLum $TargetLum -TargetSat $TargetSat
  $g60  = Invoke-Grade -Px $p60  -TargetLum $TargetLum -TargetSat $TargetSat

  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($it.cell + '_120.tga')), 120, 96, $g120)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($it.cell + '_60.tga')),   60, 48, $g60)

  # 4x nearest blowups of the DELIVERED pixels (visual inspection only)
  Save-PngFromRgba $g120 120 96 (Join-Path $PrevDir ($it.cell + '_120_x4.png'))
  $bw = 240; $bh = 192
  $big = New-Object 'byte[]' ($bw * $bh * 4)
  for ($y = 0; $y -lt $bh; $y++) {
    for ($x = 0; $x -lt $bw; $x++) {
      $so = (([int]($y / 4)) * 60 + [int]($x / 4)) * 4
      $do = (($y * $bw) + $x) * 4
      $big[$do] = $g60[$so]; $big[$do+1] = $g60[$so+1]; $big[$do+2] = $g60[$so+2]; $big[$do+3] = 255
    }
  }
  Save-PngFromRgba $big $bw $bh (Join-Path $PrevDir ($it.cell + '_60_x4.png'))

  # stats on the delivered, graded 60x48
  $colours = New-Object 'System.Collections.Generic.HashSet[string]'
  for ($i = 0; $i -lt (60 * 48); $i++) {
    $o = $i * 4
    [void]$colours.Add(('{0},{1},{2}' -f $g60[$o], $g60[$o+1], $g60[$o+2]))
  }
  $s60 = Get-CellStats2 -Px $g60 -W 60 -H 48
  $s120 = Get-CellStats2 -Px $g120 -W 120 -H 96

  $hashes += [pscustomobject]@{ cell=$it.cell; model=$it.model; sha120=(Get-HashBytes $g120); sha60=(Get-HashBytes $g60) }
  $stats  += [pscustomobject]@{
    cell=$it.cell; model=$it.model; faces=$r.Faces; meshes=$r.MeshesUsed; missTex=$r.TexturesMissing
    colours=$colours.Count; lum60=[math]::Round($s60.lum,1); sat60=[math]::Round($s60.sat,3); edge60=[math]::Round($s60.edge,1)
    lum120=[math]::Round($s120.lum,1); edge120=[math]::Round($s120.edge,1); az=$it.az; el=$it.el
  }
  Write-Host ('{0,-11} faces={1,-5} col={2,-4} lum60={3,5:N0} sat={4:N2} edge={5,5:N1} miss={6}' -f $it.cell, $r.Faces, $colours.Count, $s60.lum, $s60.sat, $s60.edge, $r.TexturesMissing)
  $ok++
}

$stats  | Export-Csv -Path (Join-Path $root 'mod\work\renderer\stats.csv')  -NoTypeInformation -Encoding ASCII
$hashes | Export-Csv -Path (Join-Path $root 'mod\work\renderer\hashes.csv') -NoTypeInformation -Encoding ASCII

# ---- distinctness --------------------------------------------------------------------------
$dupes = @()
for ($i = 0; $i -lt $hashes.Count; $i++) {
  for ($j = $i + 1; $j -lt $hashes.Count; $j++) {
    if ($hashes[$i].sha60 -eq $hashes[$j].sha60) { $dupes += ($hashes[$i].cell + ' == ' + $hashes[$j].cell) }
  }
}
$pairs = $hashes.Count * ($hashes.Count - 1) / 2
Write-Host ''
Write-Host ('rendered {0} subjects; distinct 60x48 hashes: {1} of {2}; duplicate pairs {3}/{4}' -f `
  $ok, ($hashes | Select-Object -ExpandProperty sha60 -Unique).Count, $hashes.Count, $dupes.Count, $pairs)
if ($dupes.Count) { $dupes | ForEach-Object { Write-Host ('  DUPLICATE: ' + $_) } }
Write-Host ('wrote ' + $OutDir)
