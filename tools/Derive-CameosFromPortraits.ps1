# Derive-CameosFromPortraits.ps1
# The flat 60x48 cameos are the SAME SUBJECTS as the rich 120x96 portraits. Downscale the rich
# art into the cameo cells with a high-quality filter. A 4-colour silhouette becomes a 120+
# colour icon because it inherits the portrait's gradients, lighting and detail.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-before-derive'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

# ---- subject mapping: cameo name -> portrait name that shows the same thing ----
$map = @{
  'UkrSUHeadquarters'   = 'UkrPortrait_CmdCenter'
  'UkrSUArmsDealer'     = 'UkrPortrait_ArmourPlant'
  'UkrSUBarracks'       = 'UkrPortrait_Barracks'
  'UkrSUPalace'         = 'UkrPortrait_OfficersHouse'
  'UkrSUSupplyCenter'   = 'UkrPortrait_AidDepot'
  'UkrSUBlackMarket'    = 'UkrPortrait_VolunteerCentre'
  'UkrSUTunnel'         = 'UkrPortrait_Pidpillia'
  'UkrSUStinger'        = 'UkrPortrait_IglaPost'
  'UkrSUScudStorm'      = 'UkrPortrait_Himars'
  'UkrSUScorpion'       = 'UkrPortrait_T72'
  'UkrSUMarauder'       = 'UkrPortrait_TrophyTank'
  'UkrSUQuadCannon'     = 'UkrPortrait_Shilka'
  'UkrSUTechnical'      = 'UkrPortrait_Pickup'
  'UkrSUBombTruck'      = 'UkrPortrait_DemolitionTruck'
  'UkrSUScudLauncher'   = 'UkrPortrait_HimarsMobile'
  'UkrSUWorker'         = 'UkrPortrait_Saper'
  'UkrSURebel'          = 'UkrPortrait_Strilets'
  'UkrSURPG'            = 'UkrPortrait_Hranatometnyk'
  'UkrSUTerrorist'      = 'UkrPortrait_Pidryvnyk'
  'UkrSUSaboteur'       = 'UkrPortrait_Diversant'
  'UkrSUHijacker'       = 'UkrPortrait_TrophyTeam'
  'UkrSACommand'        = 'UkrPortrait_Airfield'
  'UkrSNMig'            = 'UkrPortrait_MiG'
  'UkrSABattleDrone'    = 'UkrPortrait_Liutyi'
  'UkrSAScout'          = 'UkrPortrait_ReconDrone'
  'UkrSUInflatableT72'  = 'UkrPortrait_T72'
  'UkrSUInflatableHimars' = 'UkrPortrait_HimarsMobile'
}

# ---- load both sheets ----
function Read-Sheet([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $w + $x) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $b[$o+2], $b[$o+1], $b[$o]))
    }
  }
  return @{ Bmp = $bmp; W = $w; H = $h; Bpp = $bpp }
}

function Write-Sheet($sheet, [string]$path) {
  $w = $sheet.W; $h = $sheet.H; $bpp = $sheet.Bpp
  $div = [int]($bpp / 8)
  $hdr = New-Object byte[] 18
  $hdr[2] = 2
  $hdr[12] = $w -band 0xFF; $hdr[13] = ($w -shr 8) -band 0xFF
  $hdr[14] = $h -band 0xFF; $hdr[15] = ($h -shr 8) -band 0xFF
  $hdr[16] = $bpp; $hdr[17] = 0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $sheet.Bmp.GetPixel($x, $y)
      $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
      if ($div -eq 4) { $out.Add(255) }
    }
  }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

# ---- rect table ----
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name=$matches[1]; Tex=''; L=0;T=0;R=0;B=0 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L=[int]$matches[1]; $cur.T=[int]$matches[2]; $cur.R=[int]$matches[3]; $cur.B=[int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { $imgs += $cur; $cur = $null }
  }
}
$byName = @{}; foreach ($im in $imgs) { $byName[$im.Name] = $im }

$cameoSheetPath = Join-Path $texDir 'ukr_ui_cameos.tga'
$portSheetPath  = Join-Path $texDir 'ukr_ui_portraits.tga'
$cameo = Read-Sheet $cameoSheetPath
$port  = Read-Sheet $portSheetPath
Copy-Item $cameoSheetPath (Join-Path $bkDir 'ukr_ui_cameos.tga') -Force

$done = 0
foreach ($cameoName in $map.Keys) {
  $c = $byName[$cameoName]; $p = $byName[$map[$cameoName]]
  if (-not $c -or -not $p) { "   MISSING mapping source: $cameoName -> $($map[$cameoName])"; continue }
  if ($c.Tex -notmatch 'cameos' -or $p.Tex -notmatch 'portraits') { "   WRONG SHEET: $cameoName"; continue }
  $cw = $c.R - $c.L; $ch = $c.B - $c.T
  $pw = $p.R - $p.L; $ph = $p.B - $p.T
  # crop the portrait, scale down to cameo size with high quality
  $srcRect = New-Object System.Drawing.Rectangle $p.L, $p.T, $pw, $ph
  $crop = $port.Bmp.Clone($srcRect, $port.Bmp.PixelFormat)
  $scaled = New-Object System.Drawing.Bitmap $cw, $ch
  $g = [System.Drawing.Graphics]::FromImage($scaled)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
  $g.DrawImage($crop, (New-Object System.Drawing.Rectangle 0,0,$cw,$ch))
  $g.Dispose()
  # paste into the cameo sheet
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) { $cameo.Bmp.SetPixel($c.L + $x, $c.T + $y, $scaled.GetPixel($x, $y)) }
  }
  $scaled.Dispose(); $crop.Dispose()
  $done++
}
"cameo cells derived from portraits: $done"

Write-Sheet $cameo $cameoSheetPath
$cameo.Bmp.Dispose(); $port.Bmp.Dispose()

# ---- verify: measure the cells we just wrote ----
$b = [System.IO.File]::ReadAllBytes($cameoSheetPath)
$w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8); $off = 18; $div = 4
function Cols($cx,$cy,$cw,$ch) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) {
    $o = $off + ((($cy+$y)*$w) + ($cx+$x))*$div
    if ($o+2 -ge $b.Length) { continue }
    [void]$set.Add(($b[$o] -shl 16) -bor ($b[$o+1] -shl 8) -bor $b[$o+2])
  } }
  return $set.Count
}
"`n=== AFTER: cameo cells that were flat ==="
foreach ($n in @('UkrSUHeadquarters','UkrSUArmsDealer','UkrSUBarracks','UkrSUWorker','UkrSURebel')) {
  $im = $byName[$n]; if (-not $im) { continue }
  '   {0,-22} {1,3} colours' -f $n, (Cols $im.L $im.T ($im.R-$im.L) ($im.B-$im.T))
}
