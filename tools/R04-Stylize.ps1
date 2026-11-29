# R04-Stylize.ps1 - convert a shaded W3D render into the project's APPROVED icon language:
#   * real geometry silhouette (no hand-drawn shape guessing)
#   * lit / mid / shadow faces quantised from the render's own lighting
#   * uniform ink outline
#   * near-black plate
# This is the hybrid the brief allows: "script-drawn is acceptable IF it is clearly illustrated
# with lit/mid/shadow faces and a ground plane, not a flat silhouette."
#
# The palette is the mod's own cold steel + flag tones (Design Law forbids GLA olive), not the
# olive stencil palette.
#   light  #9aa8b4   mid #6d7b88   shadow #414c58   ink #14181c   accent #FFD700
param(
  [string]$OutDir = 'mod\work\ui\render\r04styl', 
  [double]$Separation = 1.0
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'W3DRender.ps1')
Add-Type -AssemblyName System.Drawing
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$w3d = 'mod\uk\Art\W3D'
$tex = 'mod\uk\Art\Textures'
$skel = 'mod\work\ui\render\skel'

$P_LIGHT = @(154, 168, 180)
$P_MID   = @(109, 123, 136)
$P_SHADE = @(65, 76, 88)
$P_INK   = @(20, 24, 28)
$P_ACC   = @(255, 215, 0)

function SavePng([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList $w, $h
  $rect = New-Object System.Drawing.Rectangle -ArgumentList 0, 0, $w, $h
  $bd = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $bgra = New-Object byte[] ($w * $h * 4)
  for ($i = 0; $i -lt ($w * $h * 4); $i += 4) { $bgra[$i]=$px[$i+2]; $bgra[$i+1]=$px[$i+1]; $bgra[$i+2]=$px[$i]; $bgra[$i+3]=255 }
  [System.Runtime.InteropServices.Marshal]::Copy($bgra, 0, $bd.Scan0, $w * $h * 4)
  $bmp.UnlockBits($bd)
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}

# ---- stylise: mask from the plate, 3-tone quantise on the render's own luminance, ink edge
function Invoke-Stylize([byte[]]$px, [int]$w, [int]$h, [double]$platLum, [double]$sep) {
  $n = $w * $h
  $lum = New-Object 'double[]' $n
  $mask = New-Object 'bool[]' $n
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i*4
    $l = 0.299*$px[$o] + 0.587*$px[$o+1] + 0.114*$px[$o+2]
    $lum[$i] = $l
    # the plate is a smooth low-frequency ramp; the subject is anything meaningfully off it
    if ($l -gt ($platLum + 12*$sep) -or $l -lt ($platLum - 22*$sep)) { $mask[$i] = $true }
  }
  # remove isolated speckle (1px) so the silhouette is solid
  for ($pass = 0; $pass -lt 1; $pass++) {
    $m2 = New-Object 'bool[]' $n
    [Array]::Copy($mask, $m2, $n)
    for ($y = 1; $y -lt $h-1; $y++) { for ($x = 1; $x -lt $w-1; $x++) {
      $i = $y*$w+$x
      if (-not $mask[$i]) { continue }
      $cnt = 0
      if ($mask[$i-1]){$cnt++}; if ($mask[$i+1]){$cnt++}
      if ($mask[$i-$w]){$cnt++}; if ($mask[$i+$w]){$cnt++}
      if ($cnt -eq 0) { $m2[$i] = $false }
    } }
    $mask = $m2
  }
  # subject luminance range for the 3-tone split
  $vals = New-Object System.Collections.Generic.List[double]
  for ($i = 0; $i -lt $n; $i++) { if ($mask[$i]) { $vals.Add($lum[$i]) } }
  if ($vals.Count -lt 30) { return $null }
  $vals.Sort()
  $p33 = $vals[[int]($vals.Count*0.33)]
  $p66 = $vals[[int]($vals.Count*0.70)]
  # ink = mask dilated, minus mask
  $out = New-Object byte[] ($n*4)
  for ($i = 0; $i -lt $n; $i++) {
    $o = $i*4
    if (-not $mask[$i]) {
      # plate: keep the render's own plate so the cell still has depth, slightly deepened
      $out[$o] = [byte]([Math]::Max(0, $px[$o]*0.55))
      $out[$o+1] = [byte]([Math]::Max(0, $px[$o+1]*0.55))
      $out[$o+2] = [byte]([Math]::Max(0, $px[$o+2]*0.58))
      $out[$o+3] = 255
      continue
    }
    $l = $lum[$i]
    $c = $P_SHADE
    if ($l -ge $p66) { $c = $P_LIGHT }
    elseif ($l -ge $p33) { $c = $P_MID }
    $out[$o] = [byte]$c[0]; $out[$o+1] = [byte]$c[1]; $out[$o+2] = [byte]$c[2]; $out[$o+3] = 255
  }
  # ink outline: any plate pixel adjacent to the mask
  for ($y = 1; $y -lt $h-1; $y++) { for ($x = 1; $x -lt $w-1; $x++) {
    $i = $y*$w+$x
    if ($mask[$i]) { continue }
    $near = $false
    for ($dy = -1; $dy -le 1 -and -not $near; $dy++) { for ($dx = -1; $dx -le 1; $dx++) {
      $j = ($y+$dy)*$w + ($x+$dx)
      if ($mask[$j]) { $near = $true; break } } }
    if ($near) {
      $o = $i*4
      $out[$o] = [byte]$P_INK[0]; $out[$o+1] = [byte]$P_INK[1]; $out[$o+2] = [byte]$P_INK[2]
    }
  } }
  return $out
}

function PlatLum([byte[]]$px, [int]$w, [int]$h) {
  # the plate is what the four corners are
  $s = 0.0; $c = 0
  foreach ($pt in @(@(2,2), @(($w-3),2), @(2,($h-3)), @(($w-3),($h-3)))) {
    $o = ($pt[1]*$w + $pt[0])*4
    $s += 0.299*$px[$o] + 0.587*$px[$o+1] + 0.114*$px[$o+2]; $c++
  }
  return ($s / $c)
}

$subjects = @(
  @{ n='UkrSAArtillery';        m='UKRY1HIMARS.w3d';  az=206; el=17; fill=0.90; focal=9.0; hide=''; pose='' },
  @{ n='UkrSUScudLauncher';     m='UKRY1HIMARS.w3d';  az=318; el=12; fill=0.92; focal=9.0; hide=''; pose='' },
  @{ n='UkrSUScudStorm';        m='UKRH1SCUD_A1.w3d'; az=208; el=27; fill=0.86; focal=7.0; hide=''; pose='' },
  @{ n='UkrSUInflatableHimars'; m='UKRY1HIMARS.w3d';  az=180; el=30; fill=0.88; focal=7.0; hide=''; pose='' },
  @{ n='UkrSURebel';            m='UKRI1REBEL.w3d';   az=212; el=6;  fill=0.95; focal=9.0; hide=''; pose='UIRGRD_ATA' },
  @{ n='UkrSUSaboteur';         m='UKRI6SAB.w3d';     az=238; el=6;  fill=0.95; focal=9.0; hide=''; pose='UIWRKR_RNA' },
  @{ n='UkrSUWorker';           m='UKRI6SAB.w3d';     az=196; el=6;  fill=0.95; focal=9.0; hide=''; pose='UIWRKR_IDA' },
  @{ n='UkrSUHijacker';         m='UKRI5HIJ.w3d';     az=222; el=6;  fill=0.95; focal=9.0; hide=''; pose='UIHJCK_PTD' },
  @{ n='UkrSABattleDrone';      m='UKRZ1SCOUT.w3d';   az=200; el=30; fill=0.90; focal=8.0; hide=''; pose='' },
  @{ n='UkrSAScout';            m='UKRC4SCOUT.w3d';   az=245; el=24; fill=0.90; focal=8.0; hide=''; pose='' },
  @{ n='UkrSASpGunship';        m='UKRC3LIUTYI.w3d';  az=195; el=30; fill=0.92; focal=8.0; hide=''; pose='' },
  @{ n='UkrSUGPS01';            m='UKRC5SPY.w3d';     az=225; el=34; fill=0.90; focal=8.0; hide=''; pose='' },
  @{ n='UkrSUHeadquarters';     m='UkrCmdHQ.w3d';     az=200; el=24; fill=0.84; focal=8.0; hide=''; pose='' },
  @{ n='UkrSUPalace';           m='UKRP1PAL.w3d';     az=225; el=22; fill=0.84; focal=8.0; hide=''; pose='' },
  @{ n='UkrSNMig';              m='UKRJ1MIG.w3d';     az=200; el=22; fill=0.94; focal=9.0; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose='' },
  @{ n='UkrSSMigArmor';         m='UKRJ1MIG.w3d';     az=305; el=46; fill=0.92; focal=9.0; hide='UKRJ1MIG.J1BURNERFX01 UKRJ1MIG.J1BURNERFX02'; pose='' }
)

$RW = 480; $RH = 384
foreach ($s in $subjects) {
  $r = Invoke-W3DRender -Model (Join-Path $w3d $s.m) -TexDir $tex -Hide $s.hide -Pose $s.pose `
        -W $RW -H $RH -Az ([double]$s.az) -El ([double]$s.el) -Fill ([double]$s.fill) -Horizon 0.55 `
        -Amb 0.82 -Key 0.78 -FillL 0.40 -Cap 206 -Sharpen 0.45 -Outline 0 `
        -Scene dusk -Rim 0.40 -SceneSeed 3.7 -Focal ([double]$s.focal) -Smooth 1 -BgTone 1 -GroundBlur 0.65
  $pl = PlatLum $r.Px $RW $RH
  $st = Invoke-Stylize $r.Px $RW $RH $pl $Separation
  if ($null -eq $st) { Write-Host ($s.n + ': stylize produced no mask'); continue }
  $p240 = [W3DRenderLib.Renderer]::Downsample2x($st, $RW, $RH)        # 480x384 -> 240x192
  $p120 = [W3DRenderLib.Renderer]::Downsample2x($p240, 240, 192)      # -> 120x96
  $p = [W3DRenderLib.Renderer]::Downsample2x($p120, 120, 96)          # -> 60x48 (delivery size)
  $bw=240; $bh=192; $big = New-Object 'byte[]' ($bw*$bh*4)
  for ($y=0;$y -lt $bh;$y++){ for($x=0;$x -lt $bw;$x++){
    $so = (([int]($y/4))*60 + [int]($x/4))*4
    $do = (($y*$bw)+$x)*4
    $big[$do]=$p[$so]; $big[$do+1]=$p[$so+1]; $big[$do+2]=$p[$so+2]; $big[$do+3]=255 } }
  SavePng $big $bw $bh (Join-Path $OutDir ($s.n + '.png'))
  Write-Host ('{0,-22} plateLum={1:N0}' -f $s.n, $pl)
}
Write-Host 'done'
