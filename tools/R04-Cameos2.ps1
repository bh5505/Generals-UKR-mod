# R04-Cameos2.ps1 - PRODUCTION pass 2: value-banded renders using the improvements validated
# in R04-Band / R04-AngleSweep / R04-LauncherSweep:
#   * ShadeBands 4 + UpBias  -> lit top / mid hull / shadowed side as separate flat values
#   * SpecK 0.35            -> cockpit glass + polished metal catch
#   * Desat 0.45            -> kills the olive-mud cast of the donor skins
#   * PivotRot              -> machinery posed (HIMARS launcher raised)
#   * ANIMATION poses       -> infantry in action poses, never a T-pose
#   * dark plate + rim      -> silhouette separates from the background
# Writes 60x48 TGA cells + preview PNGs into -OutDir. Never touches a shipped sheet.
param(
  [string]$OutDir = 'mod\work\ui\render\r04cells2',
  [string]$Only = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
$w3dDir = 'mod\uk\Art\W3D'
$texDir = 'mod\uk\Art\Textures'
$skelDir = 'mod\work\ui\render\skel'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# cell | model | skel | hide | pose | pivotRot | az | el | fill | focal | bands | spec
# Lighting is per category: infantry need a flatter, brighter rig (a thin figure at rim light
# becomes a dark slab), vehicles need a strong key so the hull top / side separate.
$script:Light = @{
  # Vehicles/buildings: banded values, strong key -> lit hull top / mid hull / shadowed side are
  # separate flat values (the three-band requirement).
  # Infantry: banded too, but at a HIGHER base value - a thin figure at a low base quantises into
  #   one dark band and reads as a slab (measured: rebel lum 50 at base 126 vs 96 at base 160).
  # Air: banded; the wing top/bottom split comes from UpBias.
  # measured best (R04-InfSweep, viewed at native 60x48): infantry bands=4, base=165.
  vehicle  = @{ amb=0.62; key=0.88; fill=0.34; base=126; rim=0.62; bands=4 }
  infantry = @{ amb=0.80; key=0.82; fill=0.44; base=165; rim=0.50; bands=4 }
  air      = @{ amb=0.72; key=0.90; fill=0.40; base=150; rim=0.62; bands=4 }
  building = @{ amb=0.66; key=0.86; fill=0.36; base=132; rim=0.48; bands=4 }
}
$script:Identities = @(
  # ---- GROUP 1: artillery family. Launcher RAISED so it reads as a launcher, not a flatbed.
  # angles chosen from R04-WeakSweep / R04-AngleSweep, viewed at native 60x48:
  #   az270/el12 is the one elevation that shows cab + raised pod + wheels as separate masses.
  @{ cell='UkrSAArtillery';        model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; piv='TURRETEL=x,62'; az=310; el=16; fill=0.94; focal=8.0; bands=4; spec=0.42; desat=0.45; cat='vehicle' }
  @{ cell='UkrSUScudLauncher';     model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; piv='TURRETEL=x,62'; az=230; el=16; fill=0.94; focal=8.0; bands=4; spec=0.36; desat=0.45; cat='vehicle' }
  @{ cell='UkrSUScudStorm';        model='UKRH1SCUD_A1.w3d'; skel=''; hide=''; pose=''; piv='';               az=190; el=18; fill=0.88; focal=7.5; bands=4; spec=0.20; desat=0.92; cat='building' }
  @{ cell='UkrSUInflatableHimars'; model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; piv='TURRETEL=x,0';   az=252; el=13; fill=0.90; focal=7.5; bands=4; spec=0.10; desat=0.30; cat='vehicle' }
  # ---- GROUP 2: infantry. Distinct POSE per trade (silhouette, not colour).
  @{ cell='UkrSURebel';            model='UKRI1REBEL.w3d';   skel=''; hide=''; pose='UIRGRD_ATA'; az=214; el=8; fill=0.96; focal=9.0; bands=4; spec=0.22; desat=0.30; cat='infantry' }
  @{ cell='UkrSUSaboteur';         model='UKRI6SAB.w3d';     skel=''; hide=''; pose='UIWRKR_RNA'; az=244; el=8; fill=0.96; focal=9.0; bands=4; spec=0.22; desat=0.30; cat='infantry' }
  # the real worker mesh (with its tool stand); no animation chunks, standing bind pose is fine
  @{ cell='UkrSUWorker';           model='UKRW1WORKER.w3d';  skel='UIWRKR_SKL.W3D'; hide='BOX MINED_SKIN NITRO'; pose=''; az=198; el=8; fill=0.94; focal=9.0; bands=4; spec=0.22; desat=0.30; cat='infantry' }
  @{ cell='UkrSUHijacker';         model='UKRI5HIJ.w3d';     skel=''; hide=''; pose='UIHJCK_PTD'; az=226; el=8; fill=0.96; focal=9.0; bands=4; spec=0.22; desat=0.30; cat='infantry' }
  # ---- GROUP 3: air / drone / gps
  @{ cell='UkrSABattleDrone';      model='UKRZ1SCOUT.w3d';   skel=''; hide=''; pose=''; piv=''; az=204; el=28; fill=0.92; focal=8.0; bands=4; spec=0.55; desat=0.35; cat='air' }
  @{ cell='UkrSAScout';            model='UKRC4SCOUT.w3d';   skel=''; hide=''; pose=''; piv=''; az=246; el=34; fill=0.92; focal=8.0; bands=4; spec=0.55; desat=0.35; cat='air' }
  @{ cell='UkrSASpGunship';        model='UKRC3LIUTYI.w3d';  skel=''; hide=''; pose=''; piv=''; az=172; el=8; fill=0.94; focal=8.5; bands=4; spec=0.35; desat=0.20; cat='air' }
  @{ cell='UkrSUGPS01';            model='UKRC5SPY.w3d';     skel=''; hide=''; pose=''; piv=''; az=228; el=30; fill=0.92; focal=8.0; bands=4; spec=0.55; desat=0.35; cat='air' }
  # ---- GROUP 4: buildings
  @{ cell='UkrSUHeadquarters';     model='UkrCmdHQ.w3d';     skel=''; hide=''; pose=''; piv=''; az=202; el=27; fill=0.86; focal=8.0; bands=4; spec=0.18; desat=0.40; cat='building' }
  @{ cell='UkrSUPalace';           model='UKRP1PAL.w3d';     skel=''; hide=''; pose=''; piv=''; az=228; el=24; fill=0.86; focal=8.0; bands=4; spec=0.18; desat=0.40; cat='building' }
  # ---- GROUP 5: MiG. Camo detail + belly plates vs a plain flying view.
  @{ cell='UkrSNMig';              model='UKRJ1MIG.w3d';     skel=''; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose=''; piv=''; az=202; el=26; fill=0.95; focal=9.0; bands=5; spec=0.65; desat=0.25; cat='air' }
  @{ cell='UkrSSMigArmor';         model='UKRJ1MIG.w3d';     skel=''; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose=''; piv=''; az=318; el=44; fill=0.94; focal=9.0; bands=5; spec=0.35; desat=0.55; cat='air' }
)

function SavePng([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra = New-Object byte[] ($w*$h*4)
  for ($i = 0; $i -lt ($w*$h*4); $i += 4) { $bgra[$i]=$px[$i+2]; $bgra[$i+1]=$px[$i+1]; $bgra[$i+2]=$px[$i]; $bgra[$i+3]=255 }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w*$h*4)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
function Get-Stats([byte[]]$px, [int]$w, [int]$h) {
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $lumS = 0.0; $n = $w*$h
  for ($i=0;$i -lt $n;$i++){ $o=$i*4
    $k = (($px[$o] -shl 16) -bor ($px[$o+1] -shl 8) -bor $px[$o+2])
    if ($set.ContainsKey($k)) { $set[$k]++ } else { $set[$k]=1 }
    $lumS += 0.299*$px[$o] + 0.587*$px[$o+1] + 0.114*$px[$o+2] }
  $top=0; foreach ($k in $set.Keys) { if ($set[$k] -gt $top) { $top = $set[$k] } }
  return @{ Colours=$set.Count; Lum=($lumS/$n); Dom=($top/$n) }
}
function Get-Seed([string]$id) {
  $a = [int64]2166136261
  foreach ($b in [Text.Encoding]::ASCII.GetBytes($id)) { $a = (($a -bxor $b) * 16777619) -band 0x7FFFFFFF }
  return [double](($a % 9973) / 9973.0) * 12.0
}
function Invoke-One($it, [int]$RW, [int]$RH) {
  $skp = ''
  if ($it.skel) { $skp = Join-Path $skelDir $it.skel }
  $lg = $script:Light[$it.cat]
  $r = Invoke-W3DRender -Model (Join-Path $w3dDir $it.model) -TexDir $texDir -Skeleton $skp `
        -Hide $it.hide -Pose $it.pose -PivotRot $it.piv `
        -W $RW -H $RH -Az $it.az -El $it.el -Fill $it.fill -Horizon 0.55 `
        -Amb $lg.amb -Key $lg.key -FillL $lg.fill -Cap 255 -Sharpen 0.0 -Outline 1 `
        -Scene dusk -Rim $lg.rim -SceneSeed (Get-Seed $it.cell) -Focal $it.focal -Smooth 1 `
        -BgTone 1 -GroundBlur 0.65 -Bands $lg.bands -UpBias 0.55 -SpecK $it.spec -Desat $it.desat -BaseVal $lg.base
  return $r
}

if ($SelfTest) {
  Write-Host '=== R04-Cameos2 -SelfTest ==='
  $fail = 0
  $p = $null
  foreach ($it in $script:Identities) { if ($it.cell -eq 'UkrSUPalace') { $p = $it; break } }
  $r = Invoke-One $p 240 192
  $st = Get-Stats $r.Px $r.W $r.H
  $ok1 = ($r.Faces -gt 100 -and $st.Colours -ge 24 -and $st.Dom -lt 0.80)
  Write-Host ('  case1 real render : faces={0} colours={1} dom={2:N3} -> {3}' -f $r.Faces, $st.Colours, $st.Dom, $ok1)
  if (-not $ok1) { $fail++ }

  $bad = @{ cell='X'; model='NOPE.w3d'; skel=''; hide=''; pose=''; piv=''; az=200; el=24; fill=0.85; focal=8; bands=4; spec=0.2; desat=0.4 }
  $det = $false
  try { $rb = Invoke-One $bad 240 192; $sb = Get-Stats $rb.Px $rb.W $rb.H; $det = ($rb.Faces -lt 100 -or $sb.Dom -gt 0.80) } catch { $det = $true }
  Write-Host ('  case2 broken input: detected={0}' -f $det)
  if (-not $det) { $fail++ }

  # every model/pivot must resolve; a typo'd pivot silently does nothing (the "flatbed" bug)
  $prob = @()
  foreach ($it in $script:Identities) {
    $mp2 = Join-Path $w3dDir $it.model
    if (-not (Test-Path $mp2)) { $prob += ($it.cell + ': missing model'); continue }
    $skp2=''; if ($it.skel) { $skp2 = Join-Path $skelDir $it.skel }
    $md2 = [W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp2, $skp2)
    if ($it.pose -and -not $md2.AnimPose.ContainsKey($it.pose)) { $prob += ($it.cell + ': pose ' + $it.pose + ' absent') }
    if ($it.piv) {
      $pn = ($it.piv -split '=')[0]
      $found = $false
      if ($md2.PivotNames) { foreach ($nm in $md2.PivotNames) { if ($nm -eq $pn) { $found = $true } } }
      if (-not $found) { $prob += ($it.cell + ': pivot ' + $pn + ' absent') }
    }
  }
  Write-Host ('  case3 pose/pivot : {0} problem(s)' -f $prob.Count)
  foreach ($x in $prob) { Write-Host ('    ' + $x) }
  if ($prob.Count -gt 0) { $fail++ }

  # no two identities may share the same render setup
  $k = @{}; $cl = @()
  foreach ($it in $script:Identities) {
    $key = ('{0}|{1}|{2}|{3}|{4}|{5}' -f $it.model,$it.pose,$it.piv,$it.az,$it.el,$it.focal)
    if ($k.ContainsKey($key)) { $cl += ($it.cell + '==' + $k[$key]) } else { $k[$key] = $it.cell }
  }
  Write-Host ('  case4 distinct setup: {0} clash(es)' -f $cl.Count)
  foreach ($x in $cl) { Write-Host ('    ' + $x) }
  if ($cl.Count -gt 0) { $fail++ }

  if ($fail -eq 0) { Write-Host 'RESULT: PASS'; exit 0 }
  Write-Host ('RESULT: FAIL - ' + $fail); exit 1
}

$RW = 480; $RH = 384
$ok=0; $bad2=@()
foreach ($it in $script:Identities) {
  if ($Only -and $it.cell -notmatch $Only) { continue }
  $r = Invoke-One $it $RW $RH
  if ($r.Px.Length -eq 0 -or $r.Faces -lt 30) { $bad2 += ($it.cell + ': no geometry'); continue }
  if ($r.Notes -match 'pivot-not-found|pose-not-found') { $bad2 += ($it.cell + ': ' + $r.Notes) }
  $p240 = [W3DRenderLib.Renderer]::Downsample2x($r.Px, $RW, $RH)
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)
  $p    = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)   # 60x48 delivery
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($it.cell + '_60.tga')), 60, 48, $p)
  # 4x preview of the DELIVERED pixels
  $bw=240;$bh=192; $big = New-Object 'byte[]' ($bw*$bh*4)
  for ($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){
    $so = (([int]($y/4))*60 + [int]($x/4))*4
    $do = (($y*$bw)+$x)*4
    $big[$do]=$p[$so]; $big[$do+1]=$p[$so+1]; $big[$do+2]=$p[$so+2]; $big[$do+3]=255 } }
  SavePng $big $bw $bh (Join-Path $OutDir ($it.cell + '_preview.png'))
  $st = Get-Stats $p 60 48
  '{0,-22} faces={1,-5} col={2,-4} lum={3,5:N1} dom={4:N3}' -f $it.cell,$r.Faces,$st.Colours,$st.Lum,$st.Dom
  $ok++
}
Write-Host ''
Write-Host ('rendered {0} -> {1}' -f $ok, $OutDir)
if ($bad2.Count) { $bad2 | ForEach-Object { Write-Host ('  ISSUE: ' + $_) } }




