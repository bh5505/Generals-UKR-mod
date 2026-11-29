# UiBuildCameos.ps1 - build the full Ukraine cameo set and pack it into one 512x512 TGA sheet.
#
# Route chosen: (a) restyle the existing cameo art, plus a deliberate icon style for the
# cameos whose base picture is a GLA militia figure. Rationale and the alternative are in
# mod\work\ui\HOW-CAMEOS-WORK.md section 5.
param(
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$Manifest = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv',
  [string]$OutDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$PreviewDir = 'C:\Users\libby\Default Project\mod\work\ui\preview',
  [string]$SheetName = 'ukr_ui_cameos.tga',
  [int]$SheetSize = 512,
  [int]$CellsPerRow = 8
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiCameo.ps1')

# ------------------------------------------------------------------ classification
# Every ButtonImage our faction references, and what we do with it.
# $mode:
#   'hw'     restyle + white cross   (vehicles, aircraft, drones-with-a-body)
#   'bld'    restyle + wall tryzub   (buildings)
#   'rifle'  replace: infantry silhouette, rifle
#   'rpg'    replace: infantry silhouette, launcher
#   'medic'  replace: infantry silhouette, medic
#   'drone'  replace: quadcopter icon, no soldier
#   'super'  restyle + a big yellow "special" chevron: these are superweapon/upgrade buttons
$class = @{
  # --- base GLA infantry: photographs of militia -> replaced, each with its own silhouette
  'SUWorker'      = 'bld-eng'
  'SURebel'       = 'mob'
  'SURPG'         = 'rpg'
  'SUTerrorist'   = 'saboteur'
  'SUHijacker'    = 'marksman'
  'SUAngryMob'    = 'mob'
  'SUSaboteur'    = 'saboteur'
  'SUJermanKell1' = 'marksman'
  'SNBLKLotus2'   = 'medic'

  # --- base GLA vehicles: restyle
  'SUScorpion'    = 'hw'
  'SUTechnical'   = 'hw'
  'SUMarauder'    = 'hw'
  'SUBombTruck'   = 'hw'
  'SUScudLauncher'= 'hw'
  'SUComBike'     = 'hw'
  'SUbattlebus'   = 'hw'
  'SUQuadCannon'  = 'hw'
  'SURadarVan'    = 'hw'
  'SURocketBuggy' = 'hw'
  'SUToxinTractor'= 'hw'
  'SUSupplyCenter'= 'hw'

  # --- base GLA buildings: restyle + wall emblem
  'SUHeadquarters'= 'bld'
  'SUBarracks'    = 'bld'
  'SUPalace'      = 'bld'
  'SUArmsDealer'  = 'bld'
  'SUBlackMarket' = 'bld'
  'SUStinger'     = 'bld'
  'SUTunnel'      = 'bld'
  'SUScudStorm'   = 'bld'
  'SSHideBomb'    = 'bld'

  # --- USA / China donors: restyle (we field these airframes/vehicles for real)
  'SACRaptor'     = 'hw'
  'SACCommanche'  = 'hw'
  'SAAurora'      = 'hw'
  'SAStealth'     = 'hw'
  'SAACommand'    = 'bld'
  'SAPatriot'     = 'bld'
  'SAScout'       = 'drone'
  'SASpGunship'   = 'hw'
  'SNMig'         = 'hw'

  # --- ability / upgrade icons: restyle, no decal (they are not objects)
  'SSGLAAmbush'   = 'icon'
  'SSScudStorm'   = 'icon'
  'SSRepair'      = 'icon'
  'SSAnthraxBomb' = 'icon'
  'SSRadarVanScan'= 'icon'
  'SSSpySat'      = 'icon'
  'SUGPS01'       = 'icon'
  'SUSneakAttack' = 'icon'
}

$rows = @()
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  $rows += [pscustomobject]@{
    Name = $p[0]; Texture = $p[1]; TW = [int]$p[2]; TH = [int]$p[3]
    L = [int]$p[4]; T = [int]$p[5]; R = [int]$p[6]; B = [int]$p[7]
    W = [int]$p[8]; H = [int]$p[9]; Status = $p[10]
  }
}

$sheet = UImg $SheetSize $SheetSize (UArgb 255 0 0 0)
$i = 0
$log = @()
foreach ($r in $rows) {
  $mode = if ($class.ContainsKey($r.Name)) { $class[$r.Name] } else { 'hw' }
  $img = $null
  switch ($mode) {
    { $_ -in @('rifle','rpg','medic','drone','mg','at','marksman','saboteur','mob') } {
      $img = CSilhouette $r.W $r.H $mode
      CMarkings $img 'none'
      CGrain $img 2.0 (17 + $i)
    }
    'bld-eng' {
      # The engineer/worker is a person, not a vehicle. We keep the generated silhouette WITH
      # its backdrop (dropping it left a black rectangle in the sheet - one of the bugs caught
      # by looking at the render), because a soldier-shaped hole on a transparent field is
      # unreadable against the control bar.
      $img = CSilhouette $r.W $r.H 'rifle'
      CMarkings $img 'none'
      CGrain $img 2.0 (17 + $i)
    }
    'bld' {
      $img = CLoadBase $TexDir $r.Texture $r.L $r.T $r.R $r.B
      $bm = CGrade $img
      CVignette $img 0.16
      CMarkings $img 'building' '23' -5 $bm
      CGrain $img 2.0 (17 + $i)
    }
    'icon' {
      $img = CLoadBase $TexDir $r.Texture $r.L $r.T $r.R $r.B
      $bm = CGrade $img
      CVignette $img 0.26
      CMarkings $img 'none'
      CFlagBar $img
      CGrain $img 2.0 (17 + $i)
    }
    default {
      $img = CLoadBase $TexDir $r.Texture $r.L $r.T $r.R $r.B
      $bm = CGrade $img
      CVignette $img 0.18
      # alternate the cross rotation slightly per row so the set does not look stamped
      $rot = -6 + (($i * 7) % 13) - 6
      CMarkings $img 'hardware' '23' $rot $bm
      CGrain $img 2.0 (17 + $i)
    }
  }

  # ---- blit into the packed sheet at the base-grid pitch
  $col = $i % $CellsPerRow
  $row = [int][Math]::Floor($i / $CellsPerRow)
  $dx = 1 + $col * 62
  $dy = 1 + $row * 50
  for ($y = 0; $y -lt $r.H; $y++) {
    for ($x = 0; $x -lt $r.W; $x++) {
      $c = $img.Px[$y * $r.W + $x]
      if ((UA $c) -eq 0) { continue }
      USet $sheet ($dx + $x) ($dy + $y) $c
    }
  }
  $log += [pscustomobject]@{ Name = $r.Name; Mode = $mode; X = $dx; Y = $dy; W = $r.W; H = $r.H }
  $i++
}

New-Item -ItemType Directory -Force $OutDir | Out-Null
$bytes = WriteTga32 (Join-Path $OutDir $SheetName) $SheetSize $SheetSize $sheet.Px
"wrote $SheetName  ${SheetSize}x${SheetSize}  $bytes bytes  ($($log.Count) cameos)"

# ---- preview: the whole sheet at 3x, plus a strip at true 1x
New-Item -ItemType Directory -Force $PreviewDir | Out-Null
function SavePng($img, [string]$path, [int]$scale) {
  $bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]($img.W * $scale), [int]($img.H * $scale))
  for ($y = 0; $y -lt $img.H; $y++) {
    for ($x = 0; $x -lt $img.W; $x++) {
      $c = $img.Px[$y * $img.W + $x]
      $col = [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF))
      for ($sy = 0; $sy -lt $scale; $sy++) { for ($sx = 0; $sx -lt $scale; $sx++) { $bmp.SetPixel($x * $scale + $sx, $y * $scale + $sy, $col) } }
    }
  }
  $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
  $bmp.Dispose()
}
SavePng $sheet (Join-Path $PreviewDir 'ukr_cameo_sheet.png') 2

$log | Format-Table -AutoSize | Out-String -Width 200
# The cell index is derived from the shipped INI, never from build-time memory, so it cannot
# drift from what actually shipped. (An inline Export-Csv attempt produced a 0-byte file.)
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'UiIndexCameos.ps1')
"done"
