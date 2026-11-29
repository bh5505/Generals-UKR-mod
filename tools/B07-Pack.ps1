# B07-Pack.ps1 - back up the drawn sheets, pack the rendered cells into
# ukr_ui_portraits.tga (1024x1024, 120x96 cells, 124/100 pitch) and
# ukr_ui_cameos.tga (512x512, 60x48 cells, 62/50 pitch) exactly where the
# existing MappedImage blocks expect them. Untouched cameo cells (upgrade icons
# not owned by this pass) are copied through from the old sheet byte-for-byte.
param(
  [string]$CellsDir = 'mod\work\ui\render\cells',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures'
)
$ErrorActionPreference = 'Stop'

# ---------- identity -> portrait cell name ----------
$portraitMap = @{
  'UkrPortrait_CmdCenter' = 'CmdCenter'; 'UkrPortrait_Saper' = 'Saper'
  'UkrPortrait_Strilets' = 'Strilets'; 'UkrPortrait_Hranatometnyk' = 'Hranatometnyk'
  'UkrPortrait_Pidryvnyk' = 'Pidryvnyk'; 'UkrPortrait_Diversant' = 'Diversant'
  'UkrPortrait_TrophyTeam' = 'TrophyTeam'; 'UkrPortrait_Volunteer' = 'Volunteer'
  'UkrPortrait_Mobilisation' = 'Mobilisation'; 'UkrPortrait_Sokol' = 'Sokol'
  'UkrPortrait_Vesna' = 'Vesna'; 'UkrPortrait_IglaPost' = 'IglaPost'
  'UkrPortrait_Himars' = 'HimarsBattery'; 'UkrPortrait_Barracks' = 'Barracks'
  'UkrPortrait_ArmourPlant' = 'ArmourPlant'; 'UkrPortrait_AidDepot' = 'AidDepot'
  'UkrPortrait_VolunteerCentre' = 'VolunteerCentre'; 'UkrPortrait_OfficersHouse' = 'OfficersHouse'
  'UkrPortrait_Pidpillia' = 'Pidpillia'; 'UkrPortrait_ControlledMine' = 'ControlledMine'
  'UkrPortrait_Airfield' = 'Airfield'; 'UkrPortrait_Patriot' = 'Patriot'
  'UkrPortrait_Shtab' = 'Shtab'; 'UkrPortrait_T72' = 'T72'
  'UkrPortrait_TrophyTank' = 'TrophyTank'; 'UkrPortrait_Pickup' = 'Pickup'
  'UkrPortrait_Shilka' = 'Shilka'; 'UkrPortrait_DemolitionTruck' = 'DemolitionTruck'
  'UkrPortrait_HimarsMobile' = 'HimarsMobile'; 'UkrPortrait_Abrams' = 'Abrams'
  'UkrPortrait_T64' = 'T64'; 'UkrPortrait_MiG' = 'MiG'
  'UkrPortrait_FPV' = 'FPV'; 'UkrPortrait_Bober' = 'Bober'
  'UkrPortrait_ReconDrone' = 'ReconDrone'; 'UkrPortrait_Liutyi' = 'Liutyi'
  'UkrPortrait_RebuildSite' = 'RebuildSite'
}

# ---------- identity -> cameo cell name ----------
$cameoMap = @{
  'UkrSUWorker' = 'Saper'; 'UkrSURebel' = 'Strilets'; 'UkrSURPG' = 'Hranatometnyk'
  'UkrSUTerrorist' = 'Pidryvnyk'; 'UkrSUAngryMob' = 'Mobilisation'
  'UkrSUHijacker' = 'TrophyTeam'; 'UkrSUSaboteur' = 'Diversant'
  'UkrSUScorpion' = 'T72'; 'UkrSUTechnical' = 'Pickup'
  'UkrSUQuadCannon' = 'Shilka'; 'UkrSUMarauder' = 'TrophyTank'
  'UkrSUBombTruck' = 'DemolitionTruck'; 'UkrSUScudLauncher' = 'HimarsMobile'
}

# ---------- parse the MappedImage blocks ----------
function Get-MappedRects {
  param([string]$Ini, [string]$Texture)
  $rows = @()
  $cur = $null
  foreach ($line in [IO.File]::ReadLines($Ini)) {
    if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ name = $Matches[1]; tex = ''; l = 0; t = 0; r = 0; b = 0 } }
    elseif ($cur -ne $null) {
      if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
      elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $cur.l = [int]$Matches[1]; $cur.t = [int]$Matches[2]; $cur.r = [int]$Matches[3]; $cur.b = [int]$Matches[4]
      }
      elseif ($line -match '^\s*End') {
        if ($cur.tex -eq $Texture) { $rows += [pscustomobject]@{ name = $cur.name; l = $cur.l; t = $cur.t; r = $cur.r; b = $cur.b } }
        $cur = $null
      }
    }
  }
  return $rows
}

$portRects = Get-MappedRects -Ini $IniPath -Texture 'ukr_ui_portraits.tga'
$cameoRects = Get-MappedRects -Ini $IniPath -Texture 'ukr_ui_cameos.tga'
Write-Host ('portrait rects: ' + $portRects.Count + '  cameo rects: ' + $cameoRects.Count)

# ---------- load old sheets, make backups ----------
$portOld = [IO.File]::ReadAllBytes((Join-Path $TexDir 'ukr_ui_portraits.tga'))
$cameoOld = [IO.File]::ReadAllBytes((Join-Path $TexDir 'ukr_ui_cameos.tga'))
# old sheet pixels -> backups live in mod\work\ui\backup (never in the ship tree).
# Backup-once semantics: the .bak preserves the ORIGINAL drawn art forever; later
# pack runs must never overwrite it with a rendered sheet.
$backupDir = 'mod\work\ui\backup'
New-Item -ItemType Directory -Force -Path $backupDir | Out-Null
$pb = Join-Path $backupDir 'ukr_ui_portraits_drawn.tga.bak'
$cb = Join-Path $backupDir 'ukr_ui_cameos_drawn.tga.bak'
if (-not (Test-Path $pb)) { Copy-Item (Join-Path $TexDir 'ukr_ui_portraits.tga') $pb -Force }
if (-not (Test-Path $cb)) { Copy-Item (Join-Path $TexDir 'ukr_ui_cameos.tga') $cb -Force }
Write-Host ('backups: ' + $backupDir + ' (preserved, never overwritten)')

# old sheet pixels -> RGBA top-down buffers
function OldSheetToRgba([byte[]]$b, [int]$w, [int]$h) {
  $out = New-Object byte[] ($w * $h * 4)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $d = ($iy * $w + $x) * 4
      $out[$d] = $b[$o + 2]; $out[$d + 1] = $b[$o + 1]; $out[$d + 2] = $b[$o]; $out[$d + 3] = $b[$o + 3]
    }
  }
  return $out
}
function RgbaToSheetTga([byte[]]$px, [int]$w, [int]$h, [string]$path) {
  $hdr = New-Object byte[] 18
  $hdr[2] = 2; $hdr[12] = [byte]($w -band 0xFF); $hdr[13] = [byte](($w -shr 8) -band 0xFF)
  $hdr[14] = [byte]($h -band 0xFF); $hdr[15] = [byte](($h -shr 8) -band 0xFF)
  $hdr[16] = 32; $hdr[17] = 0x08
  $outb = New-Object byte[] (18 + $w * $h * 4)
  [Array]::Copy($hdr, $outb, 18)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $s = ($iy * $w + $x) * 4
      $d = 18 + ($fy * $w + $x) * 4
      $outb[$d] = $px[$s + 2]; $outb[$d + 1] = $px[$s + 1]; $outb[$d + 2] = $px[$s]; $outb[$d + 3] = 255
    }
  }
  [IO.File]::WriteAllBytes($path, $outb)
}
function ReadCellRgba([string]$path) {
  $b = [IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $px = New-Object byte[] ($w * $h * 4)
  for ($fy = 0; $fy -lt $h; $fy++) {
    $iy = $h - 1 - $fy
    for ($x = 0; $x -lt $w; $x++) {
      $o = 18 + ($fy * $w + $x) * 4
      $d = ($iy * $w + $x) * 4
      $px[$d] = $b[$o + 2]; $px[$d + 1] = $b[$o + 1]; $px[$d + 2] = $b[$o]; $px[$d + 3] = 255
    }
  }
  return @{ px = $px; w = $w; h = $h }
}

$portBuf = OldSheetToRgba $portOld 1024 1024
$cameoBuf = OldSheetToRgba $cameoOld 512 512

# ---------- portraits: paste all 37 ----------
$pastedP = 0
foreach ($r in $portRects) {
  $id = $portraitMap[$r.name]
  if (-not $id) { Write-Host ('!! no identity for portrait cell ' + $r.name); continue }
  $cell = ReadCellRgba (Join-Path $CellsDir ($id + '_120.tga'))
  $cw = $r.r - $r.l; $ch = $r.b - $r.t
  if ($cell.w -ne $cw -or $cell.h -ne $ch) { Write-Host ('!! size mismatch ' + $r.name + ' rect=' + $cw + 'x' + $ch + ' cell=' + $cell.w + 'x' + $cell.h); continue }
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $s = ($y * $cw + $x) * 4
      $d = ((($r.t + $y) * 1024) + $r.l + $x) * 4
      $portBuf[$d] = $cell.px[$s]; $portBuf[$d + 1] = $cell.px[$s + 1]; $portBuf[$d + 2] = $cell.px[$s + 2]; $portBuf[$d + 3] = 255
    }
  }
  $pastedP++
}
Write-Host ('portraits pasted: ' + $pastedP + ' / ' + $portRects.Count)

# ---------- cameos: paste mapped, keep the rest ----------
$pastedC = 0; $keptC = 0
foreach ($r in $cameoRects) {
  $id = $cameoMap[$r.name]
  if (-not $id) { $keptC++; continue }
  $cell = ReadCellRgba (Join-Path $CellsDir ($id + '_60.tga'))
  $cw = $r.r - $r.l; $ch = $r.b - $r.t
  if ($cell.w -ne $cw -or $cell.h -ne $ch) { Write-Host ('!! size mismatch ' + $r.name + ' rect=' + $cw + 'x' + $ch); continue }
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $s = ($y * $cw + $x) * 4
      $d = ((($r.t + $y) * 512) + $r.l + $x) * 4
      $cameoBuf[$d] = $cell.px[$s]; $cameoBuf[$d + 1] = $cell.px[$s + 1]; $cameoBuf[$d + 2] = $cell.px[$s + 2]; $cameoBuf[$d + 3] = 255
    }
  }
  $pastedC++
}
Write-Host ('cameos pasted: ' + $pastedC + ', kept from old sheet: ' + $keptC)

# ---------- write ----------
RgbaToSheetTga $portBuf 1024 1024 (Join-Path $TexDir 'ukr_ui_portraits.tga')
RgbaToSheetTga $cameoBuf 512 512 (Join-Path $TexDir 'ukr_ui_cameos.tga')
Write-Host 'sheets written: ukr_ui_portraits.tga, ukr_ui_cameos.tga'
