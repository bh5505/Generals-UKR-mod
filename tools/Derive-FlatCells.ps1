# Derive-FlatCells.ps1 - the remaining flat cells, built from rich sources + composition.
# Three groups: science icons (from their subject's rich portrait), the four general
# medallions (from the rich general portraits), and the odd cameos.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-before-derive2'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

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
  return @{ Bmp=$bmp; W=$w; H=$h; Bpp=$bpp }
}
function Write-Sheet($sheet, [string]$path) {
  $w=$sheet.W; $h=$sheet.H; $div=[int]($sheet.Bpp/8)
  $hdr = New-Object byte[] 18
  $hdr[2]=2
  $hdr[12]=$w -band 0xFF; $hdr[13]=($w -shr 8) -band 0xFF
  $hdr[14]=$h -band 0xFF; $hdr[15]=($h -shr 8) -band 0xFF
  $hdr[16]=$sheet.Bpp; $hdr[17]=0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y=0; $y -lt $h; $y++) { for ($x=0; $x -lt $w; $x++) {
    $c = $sheet.Bmp.GetPixel($x,$y)
    $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
    if ($div -eq 4) { $out.Add(255) }
  } }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0}; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex=$matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4] }
    if ($lines[$i] -match '^\s*End\s*$') { $imgs += $cur; $cur=$null }
  }
}
$byName = @{}; foreach ($im in $imgs) { $byName[$im.Name] = $im }

# ---- subject -> rich portrait source (for science icons and odd cameos) ----
$srcMap = @{
  'ukr_sci_ammo'           = 'UkrPortrait_T72'
  'ukr_sci_armour'         = 'UkrPortrait_TrophyTank'
  'ukr_sci_artillery'      = 'UkrPortrait_HimarsMobile'
  'ukr_sci_counterbattery' = 'UkrPortrait_Shilka'
  'ukr_sci_deep2'          = 'UkrPortrait_Liutyi'
  'ukr_sci_ew'             = 'UkrPortrait_Shtab'
  'ukr_sci_fibre'          = 'UkrPortrait_FPV'
  'ukr_sci_mobilise'       = 'UkrPortrait_Mobilisation'
  'ukr_sci_motorpool'      = 'UkrPortrait_ArmourPlant'
  'ukr_sci_recon'          = 'UkrPortrait_ReconDrone'
  'ukr_sci_relay'          = 'UkrPortrait_Shtab'
  'ukr_sci_repair1'        = 'UkrPortrait_AidDepot'
  'ukr_sci_repair2'        = 'UkrPortrait_AidDepot'
  'ukr_sci_repair3'        = 'UkrPortrait_AidDepot'
  'ukr_sci_spg'            = 'UkrPortrait_Himars'
  'ukr_sci_territorial'    = 'UkrPortrait_Strilets'
  'UkrSUAngryMob'          = 'UkrPortrait_Mobilisation'
  'UkrSUGPS01'             = 'UkrPortrait_ReconDrone'
  'UkrSAACommand'          = 'UkrPortrait_Airfield'
  'UkrSAArtillery'         = 'UkrPortrait_HimarsMobile'
  'UkrSASpGunship'         = 'UkrPortrait_Liutyi'
  'UkrSSMigArmor'          = 'UkrPortrait_MiG'
}

$sheets = @{}
function Get-Sheet([string]$tex) {
  if (-not $sheets.ContainsKey($tex)) { $sheets[$tex] = Read-Sheet (Join-Path $texDir $tex) }
  return $sheets[$tex]
}

$done = 0
foreach ($name in $srcMap.Keys) {
  $dst = $byName[$name]; $src = $byName[$srcMap[$name]]
  if (-not $dst -or -not $src) { "   MISSING: $name"; continue }
  $ds = Get-Sheet $dst.Tex
  $ss = Get-Sheet $src.Tex
  $cw = $dst.R - $dst.L; $ch = $dst.B - $dst.T
  $pw = $src.R - $src.L; $ph = $src.B - $src.T
  $rect = New-Object System.Drawing.Rectangle $src.L, $src.T, $pw, $ph
  $crop = $ss.Bmp.Clone($rect, $ss.Bmp.PixelFormat)
  $scaled = New-Object System.Drawing.Bitmap $cw, $ch
  $g = [System.Drawing.Graphics]::FromImage($scaled)
  $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
  $g.DrawImage($crop, (New-Object System.Drawing.Rectangle 0,0,$cw,$ch))
  $g.Dispose()
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) { $ds.Bmp.SetPixel($dst.L+$x, $dst.T+$y, $scaled.GetPixel($x,$y)) } }
  $scaled.Dispose(); $crop.Dispose()
  $done++
}
"derived from portraits: $done"

# ---- general medallions: downscale the rich general portraits ----
$genMap = @{
  'UkrGeneral'      = 'UkrZelenskyPortrait192'
  'UkrZelGeneral'   = 'UkrZelenskyPortrait192'
  'UkrHromGeneral'  = 'UkrHromPortrait192'
  'UkrMelnykGeneral'= 'UkrMelnykPortrait192'
}
foreach ($prefix in $genMap.Keys) {
  $srcName = $genMap[$prefix]
  $src = $byName[$srcName]
  if (-not $src) { "   no source portrait: $srcName"; continue }
  $ss = Get-Sheet $src.Tex
  $pw = $src.R - $src.L; $ph = $src.B - $src.T
  foreach ($tint in @('blue','orng','slvr')) {
    $dstName = "${prefix}_$tint"
    $dst = $byName[$dstName]
    if (-not $dst) { "   no medallion: $dstName"; continue }
    $ds = Get-Sheet $dst.Tex
    $cw = $dst.R - $dst.L; $ch = $dst.B - $dst.T
    $rect = New-Object System.Drawing.Rectangle $src.L, $src.T, $pw, $ph
    $crop = $ss.Bmp.Clone($rect, $ss.Bmp.PixelFormat)
    $scaled = New-Object System.Drawing.Bitmap $cw, $ch
    $g = [System.Drawing.Graphics]::FromImage($scaled)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.DrawImage($crop, (New-Object System.Drawing.Rectangle 0,0,$cw,$ch))
    $g.Dispose(); $crop.Dispose()
    for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) { $ds.Bmp.SetPixel($dst.L+$x, $dst.T+$y, $scaled.GetPixel($x,$y)) } }
    $scaled.Dispose()
  }
  "   medallions done for $prefix"
}

# ---- write all touched sheets ----
foreach ($tex in $sheets.Keys) {
  $p = Join-Path $texDir $tex
  Copy-Item $p (Join-Path $bkDir $tex) -Force -ErrorAction SilentlyContinue
  Write-Sheet $sheets[$tex] $p
  "   wrote $tex"
}
foreach ($s in $sheets.Values) { $s.Bmp.Dispose() }
'DONE'
