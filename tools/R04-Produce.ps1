# R04-Produce.ps1 - FINAL cameo producer for the 16 duplicate-group cells.
#
# Recipe (each element validated by eye at native 60x48, see FOR REVIEW\r04-*.png):
#   1. Render the identity's REAL model at 480x384 with smooth per-vertex normals.
#   2. Infantry are POSED from the model's own ANIMATION chunks (never a bind-pose T-stand).
#   3. Vehicles pose machinery by named pivot rotation (HIMARS launcher raised).
#   4. Continuous shading at an elevated base value, so the mod's dark donor skins (mean lum
#      24-80) still carry their texture detail (measured local gradient 32-45 per texture).
#   5. ShadeBands 0: NO quantisation. Measured: banding kills the small detail that makes a
#      vehicle legible at 60x48 (percentile spreads collapse to exact band steps).
#   6. Neutral dark plate + single key/fill/rim rig; no tiled ground, no horizon line.
#   7. Exact silhouette mask from the zbuffer -> stretch the SUBJECT's own p2..p98 luminance to
#      [44..240]. A monotone 1-D map: it cannot invent structure, it only uses the range present.
#   8. 480x384 -> 240x192 -> 120x96 -> 60x48, all box downsamples (native 60x48, no upscale).
#
# Writes native 60x48 TGA cells + 240x192 preview PNGs. NEVER touches a shipped sheet;
# packing is tools\R04-Pack.ps1.
param(
  [string]$OutDir = 'mod\work\ui\render\r04final',
  [string]$Only = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
$w3dDir = 'mod\uk\Art\W3D'; $texDir = 'mod\uk\Art\Textures'; $skelDir = 'mod\work\ui\render\skel'
$RW = 480; $RH = 384
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# per-category light rig (validated by R04-ExposeSweep + R04-InfSweep)
$script:Light = @{
  vehicle  = @{ amb=0.66; key=0.92; fill=0.36; base=150; rim=0.64; spec=0.46; desat=0.50 }
  infantry = @{ amb=0.82; key=0.84; fill=0.46; base=178; rim=0.52; spec=0.24; desat=0.28 }
  air      = @{ amb=0.76; key=0.94; fill=0.42; base=168; rim=0.62; spec=0.55; desat=0.22 }
  building = @{ amb=0.70; key=0.90; fill=0.38; base=150; rim=0.50; spec=0.20; desat=0.62 }
}

$script:Identities = @(
  # ---- GROUP 1: artillery family (60x48). Angles from R04-TruckProfile at native size.
  @{ cell='UkrSAArtillery';        model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; piv='TURRETEL=x,62'; az=310; el=16; fill=0.94; focal=8.5; cat='vehicle' }
  @{ cell='UkrSUScudLauncher';     model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; piv='TURRETEL=x,62'; az=230; el=16; fill=0.94; focal=8.5; cat='vehicle' }
  @{ cell='UkrSUScudStorm';        model='UKRH1SCUD_A1.w3d'; skel=''; hide=''; pose=''; piv='';               az=190; el=18; fill=0.90; focal=7.5; cat='building' }
  @{ cell='UkrSUInflatableHimars'; model='UKRY1HIMARS.w3d';  skel=''; hide=''; pose=''; piv='TURRETEL=x,0';   az=252; el=13; fill=0.92; focal=7.5; cat='vehicle' }
  # ---- GROUP 2: infantry. Four DIFFERENT models/poses/silhouettes.
  @{ cell='UkrSURebel';            model='UKRI1REBEL.w3d';   skel=''; hide=''; pose='UIRGRD_ATA'; az=214; el=8; fill=0.96; focal=9.0; cat='infantry' }
  @{ cell='UkrSUSaboteur';         model='UKRI6SAB.w3d';     skel=''; hide=''; pose='UIWRKR_RNA'; az=244; el=8; fill=0.96; focal=9.0; cat='infantry' }
  @{ cell='UkrSUWorker';           model='UKRW1WORKER.w3d';  skel='UIWRKR_SKL.W3D'; hide='BOX MINED_SKIN NITRO'; pose=''; az=198; el=8; fill=0.94; focal=9.0; cat='infantry' }
  @{ cell='UkrSUHijacker';         model='UKRI5HIJ.w3d';     skel=''; hide=''; pose='UIHJCK_PTD'; az=226; el=8; fill=0.96; focal=9.0; cat='infantry' }
  # ---- GROUP 3: air / drone / gps
  @{ cell='UkrSABattleDrone';      model='UKRZ1SCOUT.w3d';   skel=''; hide=''; pose=''; piv=''; az=204; el=28; fill=0.92; focal=8.0; cat='air' }
  @{ cell='UkrSAScout';            model='UKRC4SCOUT.w3d';   skel=''; hide=''; pose=''; piv=''; az=246; el=34; fill=0.92; focal=8.0; cat='air' }
  @{ cell='UkrSASpGunship';        model='UKRC3LIUTYI.w3d';  skel=''; hide=''; pose=''; piv=''; az=172; el=8;  fill=0.94; focal=8.5; cat='air' }
  @{ cell='UkrSUGPS01';            model='UKRC5SPY.w3d';     skel=''; hide=''; pose=''; piv=''; az=228; el=30; fill=0.92; focal=8.0; cat='air' }
  # ---- GROUP 4: buildings
  @{ cell='UkrSUHeadquarters';     model='UkrCmdHQ.w3d';     skel=''; hide=''; pose=''; piv=''; az=202; el=27; fill=0.86; focal=8.0; cat='building' }
  @{ cell='UkrSUPalace';           model='UKRP1PAL.w3d';     skel=''; hide=''; pose=''; piv=''; az=228; el=24; fill=0.86; focal=8.0; cat='building' }
  # ---- GROUP 5: MiG (2 cells)
  @{ cell='UkrSNMig';              model='UKRJ1MIG.w3d';     skel=''; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose=''; piv=''; az=202; el=26; fill=0.95; focal=9.0; cat='air' }
  @{ cell='UkrSSMigArmor';         model='UKRJ1MIG.w3d';     skel=''; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose=''; piv=''; az=318; el=44; fill=0.94; focal=9.0; cat='air' }
)

function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$p){
  $b=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $r=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd=$b.LockBits($r,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bg=New-Object byte[] ($w*$h*4)
  for($i=0;$i -lt ($w*$h*4);$i+=4){$bg[$i]=$px[$i+2];$bg[$i+1]=$px[$i+1];$bg[$i+2]=$px[$i];$bg[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bg,0,$bd.Scan0,$w*$h*4)
  $b.UnlockBits($bd); $b.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}
function Get-Seed([string]$id){
  $a=[int64]2166136261
  foreach($b in [Text.Encoding]::ASCII.GetBytes($id)){ $a=(($a -bxor $b)*16777619) -band 0x7FFFFFFF }
  return [double](($a % 9973)/9973.0)*12.0
}
function Invoke-Build($it){
  $skp=''; if($it.skel){ $skp=Join-Path $skelDir $it.skel }
  $lg=$script:Light[$it.cat]
  $a=@{ Model=(Join-Path $w3dDir $it.model); TexDir=$texDir; Skeleton=$skp
    Hide=$it.hide; Pose=$it.pose; PivotRot=$it.piv; W=$RW; H=$RH; Az=$it.az; El=$it.el
    Fill=$it.fill; Horizon=0.55; Amb=$lg.amb; Key=$lg.key; FillL=$lg.fill; Cap=255
    Sharpen=0.0; Outline=1; Scene='dusk'; Rim=$lg.rim; SceneSeed=(Get-Seed $it.cell)
    Focal=$it.focal; Smooth=1; BgTone=1; GroundBlur=0.65; Bands=0; UpBias=0.55
    SpecK=$lg.spec; Desat=$lg.desat; BaseVal=$lg.base }
  $rc = Invoke-W3DRender @a
  $a['Mask']=1
  $rm = Invoke-W3DRender @a
  return @($rc, $rm)
}
# mask-driven subject value fit: stretch the subject's own range to [Lo..Hi]
function Fit-Values($rc, $rm, [double]$Lo=44, [double]$Hi=240){
  $vals=New-Object System.Collections.Generic.List[double]
  for($i=0;$i -lt ($RW*$RH);$i++){ if($rm.Px[$i*4] -lt 128){continue}; $o=$i*4
    $vals.Add(0.299*$rc.Px[$o]+0.587*$rc.Px[$o+1]+0.114*$rc.Px[$o+2]) }
  if($vals.Count -lt 200){ return @{ Px=$rc.Px; P3=0; P97=0; N=0 } }
  $vals.Sort()
  $p3=$vals[[int]($vals.Count*0.02)]; $p97=$vals[[int]($vals.Count*0.98)]
  if($p97-$p3 -lt 10){ $p97=$p3+10 }
  $k=($Hi-$Lo)/($p97-$p3)
  $out=New-Object byte[] ($RW*$RH*4)
  for($i=0;$i -lt ($RW*$RH);$i++){
    $o=$i*4
    if($rm.Px[$o] -lt 128){ $out[$o]=$rc.Px[$o];$out[$o+1]=$rc.Px[$o+1];$out[$o+2]=$rc.Px[$o+2];$out[$o+3]=255; continue }
    $r0=$rc.Px[$o];$g0=$rc.Px[$o+1];$b0=$rc.Px[$o+2]
    $l0=0.299*$r0+0.587*$g0+0.114*$b0
    $l1=($l0-$p3)*$k+$Lo
    if($l1 -lt 0){$l1=0}; if($l1 -gt 255){$l1=255}
    $rr=$l1+($r0-$l0)*1.10; $gg=$l1+($g0-$l0)*1.10; $bb=$l1+($b0-$l0)*1.10
    if($rr -lt 0){$rr=0}; if($rr -gt 255){$rr=255}
    if($gg -lt 0){$gg=0}; if($gg -gt 255){$gg=255}
    if($bb -lt 0){$bb=0}; if($bb -gt 255){$bb=255}
    $out[$o]=[byte]$rr;$out[$o+1]=[byte]$gg;$out[$o+2]=[byte]$bb;$out[$o+3]=255 }
  return @{ Px=$out; P3=$p3; P97=$p97; N=$vals.Count }
}

if ($SelfTest) {
  Write-Host '=== R04-Produce -SelfTest ==='
  $fail = 0
  # 1. a known model must produce a non-empty, non-uniform, masked render
  $p = $null
  foreach ($it in $script:Identities) { if ($it.cell -eq 'UkrSUHeadquarters') { $p=$it; break } }
  $rr = Invoke-Build $p
  $rc = $rr[0]; $rm = $rr[1]
  $mv = 0
  for ($i=0; $i -lt ($RW*$RH); $i++) { if ($rm.Px[$i*4] -ge 128) { $mv++ } }
  $frac = $mv / ($RW*$RH)
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  for ($i=0;$i -lt ($RW*$RH);$i++){ $o=$i*4
    $k=(($rc.Px[$o] -shl 16) -bor ($rc.Px[$o+1] -shl 8) -bor $rc.Px[$o+2])
    if($set.ContainsKey($k)){$set[$k]++}else{$set[$k]=1} }
  $ok1 = ($rc.Faces -gt 100 -and $set.Count -ge 60 -and $frac -gt 0.12 -and $frac -lt 0.92)
  Write-Host ('  case1 render+mask : faces={0} colours={1} maskFrac={2:N3} -> {3}' -f $rc.Faces,$set.Count,$frac,$ok1)
  if (-not $ok1) { $fail++ }

  # 2. INJECTED BREAK: a missing model must be detected, never silently turned into art
  $bad = @{ cell='SELFTEST_BAD'; model='NO_SUCH.w3d'; skel=''; hide=''; pose=''; piv=''; az=200; el=24; fill=0.85; focal=8; cat='building' }
  $det = $false
  try { $rb = Invoke-Build $bad } catch { $det = $true }
  if (-not $det) {
    $mvb=0; for($i=0;$i -lt ($RW*$RH);$i++){ if($rb[1].Px[$i*4] -ge 128){$mvb++} }
    $det = ($rb[0].Faces -lt 100 -or $mvb -eq 0)
  }
  Write-Host ('  case2 broken model : detected={0}' -f $det)
  if (-not $det) { $fail++ }

  # 3. every pose and pivot must resolve; a typo silently renders the bind pose / flatbed
  $prob=@()
  foreach ($it in $script:Identities) {
    $mp=Join-Path $w3dDir $it.model
    if (-not (Test-Path $mp)) { $prob += ($it.cell+': model missing'); continue }
    $sk=''; if($it.skel){ $sk=Join-Path $skelDir $it.skel }
    $md=[W3DRenderLib.ModelData]::LoadW3DWithSkeleton($mp,$sk)
    if ($it.pose -and -not $md.AnimPose.ContainsKey($it.pose)) { $prob += ($it.cell+': pose '+$it.pose+' absent') }
    if ($it.piv) {
      $pn=($it.piv -split '=')[0]; $fnd=$false
      if ($md.PivotNames) { foreach($nm in $md.PivotNames){ if($nm -eq $pn){$fnd=$true} } }
      if (-not $fnd) { $prob += ($it.cell+': pivot '+$pn+' absent') }
    }
  }
  Write-Host ('  case3 pose/pivot  : {0} problem(s)' -f $prob.Count)
  foreach($x in $prob){ Write-Host ('    '+$x) }
  if ($prob.Count -gt 0) { $fail++ }

  # 4. no two identities may share a render setup (would reproduce the duplicate)
  $k=@{}; $cl=@()
  foreach ($it in $script:Identities) {
    $key=('{0}|{1}|{2}|{3}|{4}|{5}' -f $it.model,$it.pose,$it.piv,$it.az,$it.el,$it.focal)
    if($k.ContainsKey($key)){ $cl += ($it.cell+'=='+$k[$key]) } else { $k[$key]=$it.cell }
  }
  Write-Host ('  case4 distinct     : {0} clash(es)' -f $cl.Count)
  foreach($x in $cl){ Write-Host ('    '+$x) }
  if ($cl.Count -gt 0) { $fail++ }

  if ($fail -eq 0) { Write-Host 'RESULT: PASS'; exit 0 }
  Write-Host ('RESULT: FAIL - '+$fail); exit 1
}

$rows=@(); $bad2=@()
foreach ($it in $script:Identities) {
  if ($Only -and $it.cell -notmatch $Only) { continue }
  $rr = Invoke-Build $it
  $rc = $rr[0]; $rm = $rr[1]
  if ($rc.Px.Length -eq 0 -or $rc.Faces -lt 30) { $bad2 += ($it.cell+': no geometry'); continue }
  if ($rc.Notes -match 'pivot-not-found|pose-not-found') { $bad2 += ($it.cell+': '+$rc.Notes) }
  $fit = Fit-Values $rc $rm
  if ($fit.N -lt 200) { $bad2 += ($it.cell+': silhouette mask empty'); continue }
  $p240=[W3DRenderLib.Renderer]::Downsample2x($fit.Px,$RW,$RH)
  $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
  $p   =[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)      # native 60x48
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($it.cell+'_60.tga')), 60, 48, $p)
  SavePng $p120 120 96 (Join-Path $OutDir ($it.cell+'_120.png'))
  $bw=240;$bh=192;$big=New-Object byte[] ($bw*$bh*4)
  for($y=0;$y -lt $bh;$y++){for($x=0;$x -lt $bw;$x++){
    $so=(([int]($y/4))*60+[int]($x/4))*4; $do=(($y*$bw)+$x)*4
    $big[$do]=$p[$so];$big[$do+1]=$p[$so+1];$big[$do+2]=$p[$so+2];$big[$do+3]=255}}
  SavePng $big $bw $bh (Join-Path $OutDir ($it.cell+'_preview.png'))
  # delivered-cell statistics
  $set=New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $lumS=0.0
  for($i=0;$i -lt (60*48);$i++){ $o=$i*4
    $k=(($p[$o] -shl 16) -bor ($p[$o+1] -shl 8) -bor $p[$o+2])
    if($set.ContainsKey($k)){$set[$k]++}else{$set[$k]=1}
    $lumS += 0.299*$p[$o]+0.587*$p[$o+1]+0.114*$p[$o+2] }
  $rows += [pscustomobject]@{ cell=$it.cell; model=$it.model; pose=$it.pose; piv=$it.piv
    az=$it.az; el=$it.el; cat=$it.cat; faces=$rc.Faces; colours=$set.Count
    lum=[Math]::Round($lumS/(60*48),1); subjP3=[Math]::Round($fit.P3,0); subjP97=[Math]::Round($fit.P97,0) }
  '{0,-22} faces={1,-5} col={2,-4} lum={3,5:N1}  subject {4:N0}..{5:N0}' -f $it.cell,$rc.Faces,$set.Count,($lumS/(60*48)),$fit.P3,$fit.P97
}
$rows | Export-Csv -Path (Join-Path $OutDir 'R04-final.csv') -NoTypeInformation
Write-Host ''
Write-Host ('cells -> ' + $OutDir)
if ($bad2.Count) { $bad2 | ForEach-Object { Write-Host ('  ISSUE: '+$_) } }
