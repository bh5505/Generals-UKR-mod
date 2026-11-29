# R04-ValueFit.ps1 - the principled exposure fix.
#
# MEASURED PROBLEM: every subject's delivered luminance spread is far too narrow (HIMARS p5..p95
# spans ~30 levels in a 60x48 cell), because the mod's donor textures are dark (mean 24-80) and a
# global tone map normalises against the plate, not the subject. So no amount of band-count tuning
# gives three separate value bands - there is not enough range to split.
#
# FIX: render the exact silhouette mask (renderer MaskOut=1 -> zbuffer coverage), measure the
# SUBJECT's own p3..p97 luminance, and stretch exactly that range to [Lo..Hi]. This is a monotone
# 1-D map of the subject's own tones: it cannot invent structure, it only uses the available range.
# Applied per subject, so a dark skin and a bright skin both land on the same readable range.
param(
  [string]$InDir = 'mod\work\ui\render\r04cells2',
  [string]$OutDir = 'mod\work\ui\render\r04fit',
  [double]$Lo = 46, [double]$Hi = 238,
  [string]$Only = ''
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3dDir = 'mod\uk\Art\W3D'; $texDir = 'mod\uk\Art\Textures'; $skelDir = 'mod\work\ui\render\skel'
$RW = 480; $RH = 384

function SavePng([byte[]]$px,[int]$w,[int]$h,[string]$p){
  $b=New-Object System.Drawing.Bitmap -ArgumentList $w,$h
  $r=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$w,$h
  $bd=$b.LockBits($r,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bg=New-Object byte[] ($w*$h*4)
  for($i=0;$i -lt ($w*$h*4);$i+=4){$bg[$i]=$px[$i+2];$bg[$i+1]=$px[$i+1];$bg[$i+2]=$px[$i];$bg[$i+3]=255}
  [System.Runtime.InteropServices.Marshal]::Copy($bg,0,$bd.Scan0,$w*$h*4)
  $b.UnlockBits($bd); $b.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
}

# read the identity table out of the production script so there is ONE source of truth
$src = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'R04-Cameos2.ps1'))
$ids = New-Object System.Collections.ArrayList
foreach ($m in [regex]::Matches($src, "@\{ cell='([^']+)';[^\n]*?model='([^']+)';[^\n]*?skel='([^']*)'; hide='([^']*)'; pose='([^']*)';(?: piv='([^']*)';)?\s*az=([\d.]+); el=([\d.]+); fill=([\d.]+); focal=([\d.]+);[^\n]*?spec=([\d.]+); desat=([\d.]+); cat='([a-z]+)'")) {
  [void]$ids.Add(@{
    cell=$m.Groups[1].Value; model=$m.Groups[2].Value; skel=$m.Groups[3].Value
    hide=$m.Groups[4].Value; pose=$m.Groups[5].Value; piv=$m.Groups[6].Value
    az=[double]$m.Groups[7].Value; el=[double]$m.Groups[8].Value; fill=[double]$m.Groups[9].Value
    focal=[double]$m.Groups[10].Value; spec=[double]$m.Groups[11].Value; desat=[double]$m.Groups[12].Value
    cat=$m.Groups[13].Value })
}
$light = @{
  vehicle  = @{ amb=0.62; key=0.88; fill=0.34; base=126; rim=0.62; bands=4 }
  infantry = @{ amb=0.80; key=0.82; fill=0.44; base=165; rim=0.50; bands=4 }
  air      = @{ amb=0.72; key=0.90; fill=0.40; base=150; rim=0.62; bands=4 }
  building = @{ amb=0.66; key=0.86; fill=0.36; base=132; rim=0.48; bands=4 }
}
Write-Host ('identities parsed from R04-Cameos2: ' + $ids.Count)
if ($ids.Count -ne 16) { Write-Host 'WARNING: expected 16 - the regex may have drifted' }

function Get-Seed([string]$id) {
  $a = [int64]2166136261
  foreach ($b in [Text.Encoding]::ASCII.GetBytes($id)) { $a = (($a -bxor $b) * 16777619) -band 0x7FFFFFFF }
  return [double](($a % 9973) / 9973.0) * 12.0
}

foreach ($it in $ids) {
  if ($Only -and $it.cell -notmatch $Only) { continue }
  $skp=''; if ($it.skel) { $skp = Join-Path $skelDir $it.skel }
  $lg = $light[$it.cat]
  $args = @{
    Model = (Join-Path $w3dDir $it.model); TexDir = $texDir; Skeleton = $skp
    Hide = $it.hide; Pose = $it.pose; PivotRot = $it.piv
    W = $RW; H = $RH; Az = $it.az; El = $it.el; Fill = $it.fill; Horizon = 0.55
    Amb = $lg.amb; Key = $lg.key; FillL = $lg.fill; Cap = 255; Sharpen = 0.0; Outline = 1
    Scene = 'dusk'; Rim = $lg.rim; SceneSeed = (Get-Seed $it.cell); Focal = $it.focal
    Smooth = 1; BgTone = 1; GroundBlur = 0.65; Bands = $lg.bands; UpBias = 0.55
    SpecK = $it.spec; Desat = $it.desat; BaseVal = $lg.base
  }
  # pass 1: colour
  $rc = Invoke-W3DRender @args
  # pass 2: exact silhouette mask from the zbuffer
  $args['Mask'] = 1
  $rm = Invoke-W3DRender @args
  # measure the SUBJECT's own luminance percentiles from the mask
  $vals = New-Object System.Collections.Generic.List[double]
  for ($i=0; $i -lt ($RW*$RH); $i++) {
    if ($rm.Px[$i*4] -lt 128) { continue }
    $o = $i*4
    $vals.Add(0.299*$rc.Px[$o] + 0.587*$rc.Px[$o+1] + 0.114*$rc.Px[$o+2])
  }
  if ($vals.Count -lt 200) { Write-Host ($it.cell + ': mask too small, skipped'); continue }
  $vals.Sort()
  $p3  = $vals[[int]($vals.Count*0.03)]
  $p97 = $vals[[int]($vals.Count*0.97)]
  if ($p97 - $p3 -lt 12) { $p97 = $p3 + 12 }
  $k = ($Hi - $Lo) / ($p97 - $p3)
  # LUT applied to the SUBJECT only; the plate keeps its own values (it is already mid-dark)
  $lut = New-Object byte[] 256
  for ($v=0; $v -lt 256; $v++) {
    $x = ($v - $p3) * $k + $Lo
    if ($x -lt 0) { $x = 0 }; if ($x -gt 255) { $x = 255 }
    $lut[$v] = [byte][Math]::Round($x)
  }
  $out = New-Object byte[] ($RW*$RH*4)
  for ($i=0; $i -lt ($RW*$RH); $i++) {
    $o = $i*4
    if ($rm.Px[$o] -lt 128) {
      # plate: unchanged
      $out[$o]=$rc.Px[$o]; $out[$o+1]=$rc.Px[$o+1]; $out[$o+2]=$rc.Px[$o+2]; $out[$o+3]=255
      continue
    }
    $r0=$rc.Px[$o]; $g0=$rc.Px[$o+1]; $b0=$rc.Px[$o+2]
    $l0 = 0.299*$r0 + 0.587*$g0 + 0.114*$b0
    $l1 = $lut[[int][Math]::Min(255,[Math]::Max(0,$l0))]
    # re-apply hue at the new luminance
    $sat = 1.15
    $rr = $l1 + ($r0 - $l0)*$sat
    $gg = $l1 + ($g0 - $l0)*$sat
    $bb = $l1 + ($b0 - $l0)*$sat
    if ($rr -lt 0){$rr=0}; if ($rr -gt 255){$rr=255}
    if ($gg -lt 0){$gg=0}; if ($gg -gt 255){$gg=255}
    if ($bb -lt 0){$bb=0}; if ($bb -gt 255){$bb=255}
    $out[$o]=[byte]$rr; $out[$o+1]=[byte]$gg; $out[$o+2]=[byte]$bb; $out[$o+3]=255
  }
  $p240=[W3DRenderLib.Renderer]::Downsample2x($out,$RW,$RH)
  $p120=[W3DRenderLib.Renderer]::Downsample2x($p240,240,192)
  $p=[W3DRenderLib.Renderer]::Downsample2x($p120,120,96)
  [W3DRenderLib.Renderer]::WriteTga((Join-Path $OutDir ($it.cell + '_60.tga')), 60, 48, $p)
  $bw=240;$bh=192;$big=New-Object byte[] ($bw*$bh*4)
  for($y=0;$y -lt $bh;$y++){for($x=0;$x -lt $bw;$x++){
    $so=(([int]($y/4))*60+[int]($x/4))*4; $do=(($y*$bw)+$x)*4
    $big[$do]=$p[$so];$big[$do+1]=$p[$so+1];$big[$do+2]=$p[$so+2];$big[$do+3]=255}}
  SavePng $big $bw $bh (Join-Path $OutDir ($it.cell + '_preview.png'))
  '{0,-22} subjectP3..P97={1,4:N0}..{2,4:N0} (spread {3,3:N0}) -> {4:N0}..{5:N0}' -f $it.cell, $p3, $p97, ($p97-$p3), $Lo, $Hi
}
Write-Host ('value-fitted cells -> ' + $OutDir)
