# R04-Cameos.ps1 - PRODUCTION cameo renderer for the duplicate-art groups.
#
# Renders each identity's REAL model, posed from its own ANIMATION data (no more T-pose
# mannequins), lit with smooth per-vertex normals, on the neutral non-repeating plate the
# brief requires. Writes native 60x48 TGA cameo cells *and* a review PNG per cell.
#
# Writes ONLY into -OutDir. It never touches a shipped sheet - packing is R04-Pack.ps1.
#
# -SelfTest renders one known model and asserts non-empty + non-uniform output, and proves the
#  rule FIRES on a deliberately broken input (that is the project's evidence standard).
param(
  [string]$OutDir = 'mod\work\ui\render\r04cells',
  [string]$Only = '',
  [switch]$SelfTest,
  [int]$RenderW = 480, [int]$RenderH = 384
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing

$w3dDir = 'mod\uk\Art\W3D'
$texDir = 'mod\uk\Art\Textures'
$skelDir = 'mod\work\ui\render\skel'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# ---------------------------------------------------------------- identity table
# cell | model | skeleton | hide | pose | az | el | fill | focal | category
# Pose names are read from each model's own ANIMATION chunks (R04-PoseList.ps1):
#   rebel/volunteer UIRGRD_{STN,IDA,IDB,STB,IDC,IDD,RNA,RNB,DTA,DTB,ATA,CHRG...}
#   rpg             UITUNF_{STA,IDA,...,CHRG}
#   hijacker        UIHJCK_{STA,IDA,IDB,RUN,DTA,...}
#   saboteur        UIWRKR_{IDA,RNA,DTA,...}
$script:Identities = @(
  # ---- GROUP 1: artillery family (4 cells, all 60x48)
  @{ cell='UkrSAArtillery';        model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; az=206; el=17; fill=0.90; focal=9.0; cat='vehicle' }
  @{ cell='UkrSUScudLauncher';     model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; az=318; el=12; fill=0.92; focal=9.0; cat='vehicle' }
  @{ cell='UkrSUScudStorm';        model='UKRH1SCUD_A1.w3d'; skel=''; hide=''; pose=''; az=208; el=27; fill=0.86; focal=7.0; cat='building' }
  @{ cell='UkrSUInflatableHimars'; model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; az=180; el=30; fill=0.88; focal=7.0; cat='vehicle' }
  # ---- GROUP 2: infantry (4 cells)
  @{ cell='UkrSURebel';            model='UKRI1REBEL.w3d';   skel=''; hide=''; pose='UIRGRD_ATA';    az=212; el=6;  fill=0.95; focal=9.0; cat='infantry' }
  @{ cell='UkrSUSaboteur';         model='UKRI6SAB.w3d';     skel=''; hide=''; pose='UIWRKR_RNA';    az=238; el=6;  fill=0.95; focal=9.0; cat='infantry' }
  @{ cell='UkrSUWorker';           model='UKRI6SAB.w3d';     skel=''; hide=''; pose='UIWRKR_IDA';    az=196; el=6;  fill=0.95; focal=9.0; cat='infantry' }
  @{ cell='UkrSUHijacker';         model='UKRI5HIJ.w3d';     skel=''; hide=''; pose='UIHJCK_PTD';    az=222; el=6;  fill=0.95; focal=9.0; cat='infantry' }
  # ---- GROUP 3: air / drone / gps (4 cells)
  @{ cell='UkrSABattleDrone';      model='UKRZ1SCOUT.w3d';   skel=''; hide=''; pose=''; az=200; el=30; fill=0.90; focal=8.0; cat='air' }
  @{ cell='UkrSAScout';            model='UKRC4SCOUT.w3d';   skel=''; hide=''; pose=''; az=245; el=24; fill=0.90; focal=8.0; cat='air' }
  @{ cell='UkrSASpGunship';        model='UKRC3LIUTYI.w3d';  skel=''; hide=''; pose=''; az=195; el=30; fill=0.92; focal=8.0; cat='air' }
  @{ cell='UkrSUGPS01';            model='UKRC5SPY.w3d';     skel=''; hide=''; pose=''; az=225; el=34; fill=0.90; focal=8.0; cat='air' }
  # ---- GROUP 4: buildings (2 cells)
  @{ cell='UkrSUHeadquarters';     model='UkrCmdHQ.w3d';     skel=''; hide=''; pose=''; az=200; el=24; fill=0.84; focal=8.0; cat='building' }
  @{ cell='UkrSUPalace';           model='UKRP1PAL.w3d';     skel=''; hide=''; pose=''; az=225; el=22; fill=0.84; focal=8.0; cat='building' }
  # ---- GROUP 5: MiG (2 cells)
  @{ cell='UkrSNMig';              model='UKRJ1MIG.w3d';     skel=''; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose=''; az=200; el=22; fill=0.94; focal=9.0; cat='air' }
  @{ cell='UkrSSMigArmor';         model='UKRJ1MIG.w3d';     skel=''; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose=''; az=305; el=46; fill=0.92; focal=9.0; cat='air' }
)

# ---------------------------------------------------------------- image helpers
function SavePng([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra = New-Object byte[] ($w * $h * 4)
  for ($i = 0; $i -lt ($w * $h * 4); $i += 4) {
    $bgra[$i] = $px[$i+2]; $bgra[$i+1] = $px[$i+1]; $bgra[$i+2] = $px[$i]; $bgra[$i+3] = 255
  }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w * $h * 4)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# mean Sobel edge energy - "is there actually structure here, or a flat fill?"
function Get-EdgeEnergy([byte[]]$px, [int]$w, [int]$h) {
  $lum = New-Object 'double[]' ($w * $h)
  for ($i = 0; $i -lt ($w * $h); $i++) {
    $o = $i * 4
    $lum[$i] = 0.299 * $px[$o] + 0.587 * $px[$o+1] + 0.114 * $px[$o+2]
  }
  $sum = 0.0; $n = 0
  for ($y = 1; $y -lt $h - 1; $y++) {
    for ($x = 1; $x -lt $w - 1; $x++) {
      $gx = -$lum[($y-1)*$w + $x-1] - 2*$lum[$y*$w + $x-1] - $lum[($y+1)*$w + $x-1] + $lum[($y-1)*$w + $x+1] + 2*$lum[$y*$w + $x+1] + $lum[($y+1)*$w + $x+1]
      $gy = -$lum[($y-1)*$w + $x-1] - 2*$lum[($y-1)*$w + $x] - $lum[($y-1)*$w + $x+1] + $lum[($y+1)*$w + $x-1] + 2*$lum[($y+1)*$w + $x] + $lum[($y+1)*$w + $x+1]
      $sum += [Math]::Sqrt($gx * $gx + $gy * $gy)
      $n++
    }
  }
  if ($n -eq 0) { return 0 }
  return ($sum / $n)
}

function Get-PxStats([byte[]]$px, [int]$w, [int]$h) {
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $lumS = 0.0
  $n = $w * $h
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $k = (($px[$o] -shl 16) -bor ($px[$o+1] -shl 8) -bor $px[$o+2])
    if ($set.ContainsKey($k)) { $set[$k]++ } else { $set[$k] = 1 }
    $lumS += 0.299 * $px[$o] + 0.587 * $px[$o+1] + 0.114 * $px[$o+2]
  }
  $top = 0
  foreach ($key in $set.Keys) { if ($set[$key] -gt $top) { $top = $set[$key] } }
  return @{ Colours = $set.Count; Lum = ($lumS / $n); Dom = ($top / $n) }
}

# Tone-shape the subject into the readable band without inventing structure.
# A flat per-channel gamma on the SUBJECT pixels only (mask from the render's own outline-free
# pass is not available, so use a luminance percentile clip over the whole frame, which the
# neutral plate makes safe: the plate occupies a narrow band at the bottom of the histogram).
function Invoke-ToneMap([byte[]]$px, [int]$w, [int]$h, [double]$Lo = 0.03, [double]$Hi = 0.99,
                        [double]$OutLo = 30, [double]$OutHi = 214, [double]$SatK = 1.18) {
  $n = $w * $h
  $hist = New-Object 'int[]' 256
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $l = [int](0.299 * $px[$o] + 0.587 * $px[$o+1] + 0.114 * $px[$o+2])
    if ($l -lt 0) { $l = 0 }; if ($l -gt 255) { $l = 255 }
    $hist[$l]++
  }
  $acc = 0; $loV = 0; $hiV = 255
  for ($v = 0; $v -lt 256; $v++) { $acc += $hist[$v]; if ($acc -ge [int]($n * $Lo)) { $loV = $v; break } }
  $acc = 0
  for ($v = 0; $v -lt 256; $v++) { $acc += $hist[$v]; if ($acc -ge [int]($n * $Hi)) { $hiV = $v; break } }
  if ($hiV - $loV -lt 10) { $loV = 0; $hiV = 255 }
  $k = ($OutHi - $OutLo) / ($hiV - $loV)
  $lut = New-Object byte[] 256
  for ($v = 0; $v -lt 256; $v++) {
    $x = ($v - $loV) * $k + $OutLo
    if ($x -lt 0) { $x = 0 }; if ($x -gt 255) { $x = 255 }
    $lut[$v] = [byte][Math]::Round($x)
  }
  $out = New-Object byte[] ($n * 4)
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i * 4
    $r = $px[$o]; $g = $px[$o+1]; $b = $px[$o+2]
    $l = 0.299*$r + 0.587*$g + 0.114*$b
    $l2 = $lut[[int]$l]
    $rr = $l2 + ($r - $l) * $SatK
    $gg = $l2 + ($g - $l) * $SatK
    $bb = $l2 + ($b - $l) * $SatK
    if ($rr -lt 0) { $rr = 0 }; if ($rr -gt 255) { $rr = 255 }
    if ($gg -lt 0) { $gg = 0 }; if ($gg -gt 255) { $gg = 255 }
    if ($bb -lt 0) { $bb = 0 }; if ($bb -gt 255) { $bb = 255 }
    $out[$o] = [byte]$rr; $out[$o+1] = [byte]$gg; $out[$o+2] = [byte]$bb; $out[$o+3] = 255
  }
  return $out
}

# Deterministic per-cell seed so no two cells share a backdrop (the brief's rule).
function Get-CellSeed([string]$id) {
  $acc = [int64]2166136261
  foreach ($b in [Text.Encoding]::ASCII.GetBytes($id)) { $acc = (($acc -bxor $b) * 16777619) -band 0x7FFFFFFF }
  return [double](($acc % 9973) / 9973.0) * 12.0
}

function Invoke-RenderOne($it, [int]$W, [int]$H) {
  $mp = Join-Path $w3dDir $it.model
  $skp = ''
  if ($it.skel) { $skp = Join-Path $skelDir $it.skel }
  $r = Invoke-W3DRender -Model $mp -TexDir $texDir -Skeleton $skp -Hide $it.hide -Pose $it.pose `
        -W $W -H $H -Az $it.az -El $it.el -Fill $it.fill -Horizon 0.55 `
        -Amb 0.82 -Key 0.78 -FillL 0.40 -Cap 206 -Sharpen 0.45 -Outline 1 `
        -Scene dusk -Rim 0.40 -SceneSeed (Get-CellSeed $it.cell) -Focal $it.focal -Smooth 1 `
        -BgTone 1 -GroundBlur 0.65
  return $r
}

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  $fail = 0
  Write-Host '=== R04-Cameos -SelfTest ==='
  $probe = $null
  foreach ($it in $script:Identities) { if ($it.cell -eq 'UkrSUHeadquarters') { $probe = $it; break } }
  if (-not $probe) { Write-Host 'SELFTEST FAIL: probe identity missing'; exit 1 }

  # case 1: a known-good model must render non-empty and non-uniform.
  # The Uniformity test must be able to tell REAL ART from a flat placeholder: a placeholder is
  # 4-12 colours with one tone owning >90% of the frame (that is the GROK-DELIVERY-AUDIT defect).
  # A smooth gradient backdrop legitimately has a lower colour count than noisy painted art, so
  # the floor is 64 colours, plus a real edge-energy requirement.
  $r = Invoke-RenderOne $probe 240 192
  $nonEmpty = ($r.Faces -gt 100)
  $st = Get-PxStats $r.Px $r.W $r.H
  $edge = Get-EdgeEnergy $r.Px $r.W $r.H
  $nonUniform = ($st.Colours -ge 64 -and $st.Dom -lt 0.75 -and $edge -ge 8.0)
  Write-Host ('  case1 good render   : faces={0} colours={1} dom={2:N3} edge={3:N1} -> nonEmpty={4} nonUniform={5}' -f `
    $r.Faces, $st.Colours, $st.Dom, $edge, $nonEmpty, $nonUniform)
  if (-not ($nonEmpty -and $nonUniform)) { $fail++; Write-Host '    FAIL' }

  # case 2 (INJECTED BREAK): a model path that does not exist must be REPORTED, not silently
  # turned into a valid-looking image. This proves the check can go red.
  $bad = @{ cell='SELFTEST_BAD'; model='NO_SUCH_MODEL_XYZ.w3d'; skel=''; hide=''; pose=''; az=200; el=24; fill=0.85; focal=8; cat='building' }
  $threw = $false
  $rb = $null
  try { $rb = Invoke-RenderOne $bad 240 192 } catch { $threw = $true }
  $badDetected = $threw
  if (-not $threw -and $rb) {
    $sbad = Get-PxStats $rb.Px $rb.W $rb.H
    # a missing model renders as pure background: few colours, one dominant tone
    $badDetected = ($rb.Faces -lt 100 -or $sbad.Dom -gt 0.75)
    Write-Host ('    (no throw; faces={0} colours={1} dom={2:N3})' -f $rb.Faces, $sbad.Colours, $sbad.Dom)
  }
  Write-Host ('  case2 broken input  : detected={0} (threw={1})' -f $badDetected, $threw)
  if (-not $badDetected) { $fail++; Write-Host '    FAIL - a broken model produced plausible art' }

  # case 3: every identity's model file must exist and every requested pose must be present.
  # A typo'd pose silently falls back to the bind pose (the T-pose bug), so assert it.
  $poseMiss = @()
  foreach ($it in $script:Identities) {
    $mp = Join-Path $w3dDir $it.model
    if (-not (Test-Path $mp)) { $poseMiss += ($it.cell + ': missing model ' + $it.model); continue }
    if ($it.pose) {
      $skp = ''
      if ($it.skel) { $skp = Join-Path $skelDir $it.skel }
      $md = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp, $skp)
      if (-not $md.AnimPose.ContainsKey($it.pose)) {
        $poseMiss += ($it.cell + ': pose ' + $it.pose + ' NOT in ' + $it.model + ' (has: ' + (@($md.AnimNames) -join ',') + ')')
      }
    }
  }
  Write-Host ('  case3 pose presence : {0} problem(s)' -f $poseMiss.Count)
  foreach ($p in $poseMiss) { Write-Host ('    ' + $p) }
  if ($poseMiss.Count -gt 0) { $fail++ }

  # case 4: distinctness of the CELL table itself - no two identities may share
  # model+pose+az+el (which would reproduce the very duplicate this work exists to fix)
  $keys = @{}
  $clash = @()
  foreach ($it in $script:Identities) {
    $k = ('{0}|{1}|{2}|{3}|{4}' -f $it.model, $it.pose, $it.az, $it.el, $it.focal)
    if ($keys.ContainsKey($k)) { $clash += ($it.cell + ' == ' + $keys[$k]) } else { $keys[$k] = $it.cell }
  }
  Write-Host ('  case4 table unique  : {0} clash(es)' -f $clash.Count)
  foreach ($c in $clash) { Write-Host ('    ' + $c) }
  if ($clash.Count -gt 0) { $fail++ }

  if ($fail -eq 0) { Write-Host 'RESULT: PASS - renderer produces real, distinct, posed art'; exit 0 }
  Write-Host ('RESULT: FAIL - {0} case(s) failed' -f $fail)
  exit 1
}

# ---------------------------------------------------------------- main
$ok = 0; $failList = @()
$rows = @()
foreach ($it in $script:Identities) {
  if ($Only -and $it.cell -notmatch $Only) { continue }
  $sw = [Diagnostics.Stopwatch]::StartNew()
  try { $r = Invoke-RenderOne $it $RenderW $RenderH }
  catch { $failList += ($it.cell + ': ' + $_.Exception.Message); continue }
  if ($r.Px.Length -eq 0 -or $r.Faces -lt 30) { $failList += ($it.cell + ': no geometry (faces=' + $r.Faces + ')'); continue }

  $mapped = Invoke-ToneMap $r.Px $r.W $r.H
  # 480x384 -> 60x48 is exactly 8x: two box downsamples to 240x192 then 120x96, then 4x box
  $p240 = [W3DRenderLib.Renderer]::Downsample2x($mapped, $RenderW, $RenderH)
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)
  $p60  = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)
  $p30  = [W3DRenderLib.Renderer]::Downsample2x($p60, 60, 48)     # 60x48 from 120x96

  # store at native cameo size (TGA) - the packer reads these
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($it.cell + '_60.tga')), 60, 48, $p60)
  SavePng $p60 60 48 (Join-Path $OutDir ($it.cell + '_60.png'))
  SavePng $p120 120 96 (Join-Path $OutDir ($it.cell + '_120.png'))
  # a 4x preview of the actual delivered pixels
  $big = New-Object 'byte[]' (60 * 4 * 48 * 4 * 4)
  $bw = 240; $bh = 192
  for ($y = 0; $y -lt $bh; $y++) {
    for ($x = 0; $x -lt $bw; $x++) {
      $sx = [int]($x / 4); $sy = [int]($y / 4)
      $so = (($sy * 60) + $sx) * 4
      $do = (($y * $bw) + $x) * 4
      $big[$do] = $p60[$so]; $big[$do+1] = $p60[$so+1]; $big[$do+2] = $p60[$so+2]; $big[$do+3] = 255
    }
  }
  SavePng $big $bw $bh (Join-Path $OutDir ($it.cell + '_preview.png'))

  $st = Get-PxStats $p60 60 48
  $rows += [pscustomobject]@{ cell=$it.cell; model=$it.model; pose=$it.pose; faces=$r.Faces
    colours=$st.Colours; lum=[Math]::Round($st.Lum,1); dom=[Math]::Round($st.Dom,3)
    missTex=$r.TexturesMissing; ms=[int]$sw.ElapsedMilliseconds }
  $ok++
  Write-Host ('{0,-22} faces={1,-5} colours={2,-4} lum={3,5:N1} dom={4:N3} miss={5} {6}ms' -f `
    $it.cell, $r.Faces, $st.Colours, $st.Lum, $st.Dom, $r.TexturesMissing, [int]$sw.ElapsedMilliseconds)
}
$rows | Export-Csv -Path (Join-Path $OutDir 'R04-cells.csv') -NoTypeInformation
Write-Host ''
Write-Host ('rendered {0} cells -> {1}' -f $ok, $OutDir)
if ($failList.Count) { Write-Host ('FAILURES (' + $failList.Count + ')'); $failList | ForEach-Object { Write-Host ('  ' + $_) } }
