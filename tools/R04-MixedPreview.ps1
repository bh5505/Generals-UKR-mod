# R04-MixedPreview.ps1 - preview cells for the MIXED groups, where replacing one half of a
# duplicate pair cannot fix the gate on its own. Rendered for completeness/rollback only;
# the report recommends NOT packing these until a full-group fix exists.
param([string]$OutDir = 'mod\work\ui\render\r04final')
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
$RW=480;$RH=384
function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$p){
  $b=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $r=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd=$b.LockBits($r,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bg=New-Object byte[] ($w*$h*4)
  for($i=0;$i -lt ($w*$h*4);$i+=4){$bg[$i]=$px[$i+2];$bg[$i+1]=$px[$i+1];$bg[$i+2]=$px[$i];$bg[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bg,0,$bd.Scan0,$w*$h*4)
  $b.UnlockBits($bd); $b.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}
function FitM($rc,$rm){
  $vals=New-Object System.Collections.Generic.List[double]
  for($i=0;$i -lt ($RW*$RH);$i++){ if($rm.Px[$i*4] -lt 128){continue}; $o=$i*4
    $vals.Add(0.299*$rc.Px[$o]+0.587*$rc.Px[$o+1]+0.114*$rc.Px[$o+2]) }
  if($vals.Count -lt 200){ return $rc.Px }
  $vals.Sort(); $p3=$vals[[int]($vals.Count*0.02)]; $p97=$vals[[int]($vals.Count*0.98)]
  if($p97-$p3 -lt 10){ $p97=$p3+10 }
  $k=(240-44)/($p97-$p3)
  $out=New-Object byte[] ($RW*$RH*4)
  for($i=0;$i -lt ($RW*$RH);$i++){ $o=$i*4
    if($rm.Px[$o] -lt 128){ $out[$o]=$rc.Px[$o];$out[$o+1]=$rc.Px[$o+1];$out[$o+2]=$rc.Px[$o+2];$out[$o+3]=255; continue }
    $r0=$rc.Px[$o];$g0=$rc.Px[$o+1];$b0=$rc.Px[$o+2]
    $l0=0.299*$r0+0.587*$g0+0.114*$b0
    $l1=($l0-$p3)*$k+44; if($l1 -lt 0){$l1=0}; if($l1 -gt 255){$l1=255}
    $rr=$l1+($r0-$l0)*1.10; $gg=$l1+($g0-$l0)*1.10; $bb=$l1+($b0-$l0)*1.10
    if($rr -lt 0){$rr=0}; if($rr -gt 255){$rr=255}
    if($gg -lt 0){$gg=0}; if($gg -gt 255){$gg=255}
    if($bb -lt 0){$bb=0}; if($bb -gt 255){$bb=255}
    $out[$o]=[byte]$rr;$out[$o+1]=[byte]$gg;$out[$o+2]=[byte]$bb;$out[$o+3]=255 }
  return $out
}
# the stale half of each mixed group: a DIFFERENT subject so it stops matching its twin
$jobs = @(
  # UkrSUScudLauncher (used) vs UkrSUInflatableHimars (used, allowed pair) - and vs
  # UkrSAArtillery / UkrSUScudStorm (both orphans). Give the LAUNCHER a launcher-specific view.
  @{ c='UkrSUScudLauncher'; m='UKRY1HIMARS.w3d'; piv='TURRETEL=x,62'; az=285; el=24; cat='vehicle' }
  @{ c='UkrSUInflatableHimars'; m='UKRY1HIMARS.w3d'; piv='TURRETEL=x,0'; az=252; el=13; cat='vehicle' }
  @{ c='UkrSAArtillery'; m='UKRY1HIMARS.w3d'; piv='TURRETEL=x,62'; az=310; el=16; cat='vehicle' }
  @{ c='UkrSUScudStorm'; m='UKRH1SCUD_A1.w3d'; piv=''; az=190; el=18; cat='building' }
  @{ c='UkrSABattleDrone'; m='UKRZ1SCOUT.w3d'; piv=''; az=204; el=28; cat='air' }
  @{ c='UkrSUGPS01'; m='UKRC5SPY.w3d'; piv=''; az=228; el=30; cat='air' }
  @{ c='UkrSASpGunship'; m='UKRC3LIUTYI.w3d'; piv=''; az=172; el=8; cat='air' }
  @{ c='UkrSAScout'; m='UKRC4SCOUT.w3d'; piv=''; az=246; el=34; cat='air' }
  @{ c='UkrSSMigArmor'; m='UKRJ1MIG.w3d'; piv=''; az=318; el=44; cat='air'; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02' }
  @{ c='UkrSNMig'; m='UKRJ1MIG.w3d'; piv=''; az=202; el=26; cat='air'; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02' }
  @{ c='UkrSUHeadquarters'; m='UkrCmdHQ.w3d'; piv=''; az=202; el=27; cat='building' }
  @{ c='UkrSUPalace'; m='UKRP1PAL.w3d'; piv=''; az=228; el=24; cat='building' }
)
$light = @{
  vehicle=@{amb=0.66;key=0.92;fill=0.36;base=150;rim=0.64;spec=0.46;desat=0.50}
  air=@{amb=0.76;key=0.94;fill=0.42;base=168;rim=0.62;spec=0.55;desat=0.22}
  building=@{amb=0.70;key=0.90;fill=0.38;base=150;rim=0.50;spec=0.20;desat=0.62}
}
foreach($j in $jobs){
  $lg=$light[$j.cat]
  $hd=''
  if($j.ContainsKey('hide')){ $hd=$j.hide }
  $a=@{ Model=('mod\uk\Art\W3D\'+$j.m); TexDir='mod\uk\Art\Textures'; Skeleton=''
    Hide=$hd; Pose=''; PivotRot=$j.piv; W=$RW; H=$RH; Az=[double]$j.az; El=[double]$j.el
    Fill=0.92; Horizon=0.55; Amb=[double]$lg.amb; Key=[double]$lg.key; FillL=[double]$lg.fill
    Cap=255; Sharpen=0.0; Outline=1; Scene='dusk'; Rim=[double]$lg.rim; SceneSeed=5.1
    Focal=8.5; Smooth=1; BgTone=1; GroundBlur=0.65; Bands=0; UpBias=0.55
    SpecK=[double]$lg.spec; Desat=[double]$lg.desat; BaseVal=[double]$lg.base }
  $rc=Invoke-W3DRender @a
  $a['Mask']=1
  $rm=Invoke-W3DRender @a
  $px=FitM $rc $rm
  $p240=[W3DRenderLib.Renderer]::Downsample2x($px,$RW,$RH)
  $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
  $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($j.c+'_60.tga')),60,48,$p)
  $bw=240;$bh=192;$big=New-Object byte[] ($bw*$bh*4)
  for($y=0;$y -lt $bh;$y++){for($x=0;$x -lt $bw;$x++){
    $so=(([int]($y/4))*60+[int]($x/4))*4; $do=(($y*$bw)+$x)*4
    $big[$do]=$p[$so];$big[$do+1]=$p[$so+1];$big[$do+2]=$p[$so+2];$big[$do+3]=255}}
  SavePng $big $bw $bh (Join-Path $OutDir ($j.c+'_preview.png'))
  '{0,-24} faces={1,-5} ok' -f $j.c,$rc.Faces
}
