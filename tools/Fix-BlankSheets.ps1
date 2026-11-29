# Fix-BlankSheets.ps1
# ukr_sci60.tga and ukr_ui_upg60.tga are entirely blank (1 colour) - every cell renders as an
# empty square in game. Rebuild them by deriving each cell from the rich portrait that shows
# the same subject, plus a procedural ground plane so even unmapped cells have tonal range.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-blank-sheets'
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
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}
$byName=@{}; foreach($im in $imgs){$byName[$im.Name]=$im}

# Every science/upgrade icon -> the portrait whose subject it depicts.
$subject = @{
  'ukr_sci_recon'          = 'UkrPortrait_ReconDrone'
  'ukr_sci_repair'         = 'UkrPortrait_AidDepot'
  'ukr_sci_fpv'            = 'UkrPortrait_FPV'
  'ukr_sci_territorial'    = 'UkrPortrait_Strilets'
  'ukr_sci_salvage'        = 'UkrPortrait_TrophyTeam'
  'ukr_sci_motorpool'      = 'UkrPortrait_ArmourPlant'
  'ukr_sci_relay'          = 'UkrPortrait_Shtab'
  'ukr_sci_fibre'          = 'UkrPortrait_Bober'
  'ukr_sci_artillery'      = 'UkrPortrait_HimarsMobile'
  'ukr_sci_spg'            = 'UkrPortrait_Himars'
  'ukr_sci_ammo'           = 'UkrPortrait_T72'
  'ukr_sci_armour'         = 'UkrPortrait_TrophyTank'
  'ukr_sci_ew'             = 'UkrPortrait_Shtab'
  'ukr_sci_counterbattery' = 'UkrPortrait_Shilka'
  'ukr_sci_repair1'        = 'UkrPortrait_AidDepot'
  'ukr_sci_repair2'        = 'UkrPortrait_AidDepot'
  'ukr_sci_repair3'        = 'UkrPortrait_AidDepot'
  'ukr_sci_himars'         = 'UkrPortrait_Himars'
  'ukr_sci_air'            = 'UkrPortrait_MiG'
  'ukr_sci_deep2'          = 'UkrPortrait_Liutyi'
  'ukr_sci_mobilise'       = 'UkrPortrait_Mobilisation'
  'ukr_upg_salvage'        = 'UkrPortrait_TrophyTeam'
  'ukr_upg_ap'             = 'UkrPortrait_T64'
  'ukr_upg_armour'         = 'UkrPortrait_Abrams'
  'ukr_upg_cbt'            = 'UkrPortrait_Shilka'
  'ukr_upg_fibre'          = 'UkrPortrait_FPV'
  'ukr_upg_mig'            = 'UkrPortrait_MiG'
  'ukr_act_repair'         = 'UkrPortrait_AidDepot'
  'ukr_unit_recon'         = 'UkrPortrait_ReconDrone'
  'ukr_unit_fpv'           = 'UkrPortrait_FPV'
  'ukr_upg2_coats'         = 'UkrPortrait_Saper'
  'ukr_upg2_roofcages'     = 'UkrPortrait_CmdCenter'
  'ukr_upg2_netpaint'      = 'UkrPortrait_Strilets'
  'ukr_upg2_vehiclecages'  = 'UkrPortrait_Pickup'
  'UkrShotB_CC'            = 'UkrPortrait_CmdCenter'
  'UkrShotP_CC'            = 'UkrPortrait_CmdCenter'
  'UkrShotB_Hole'          = 'UkrPortrait_RebuildSite'
  'UkrShotP_Hole'          = 'UkrPortrait_RebuildSite'
}

$sheets = @{}
function Get-Sheet([string]$tex) {
  if (-not $sheets.ContainsKey($tex)) { $sheets[$tex] = Read-Sheet (Join-Path $texDir $tex) }
  return $sheets[$tex]
}

# ---- A graded ground plane, so a cell is never a single flat colour ----
function Render-Cell([int]$cw, [int]$ch, $srcBmp, $srcRect) {
  $bmp = New-Object System.Drawing.Bitmap $cw, $ch
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $rect = New-Object System.Drawing.Rectangle 0, 0, $cw, $ch
  # multi-stop ground gradient: warm horizon fading to dark earth
  $topC = [System.Drawing.Color]::FromArgb(255, 78, 82, 66)
  $midC = [System.Drawing.Color]::FromArgb(255, 50, 54, 42)
  $botC = [System.Drawing.Color]::FromArgb(255, 18, 21, 17)
  $b1 = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $topC, $midC, 90
  $halfH = [Math]::Max(1, [int]($ch/2))
  $half = New-Object System.Drawing.Rectangle (0), (0), $cw, $halfH
  $g.FillRectangle($b1, $half)
  $b1.Dispose()
  $half2Y = [int]($ch/2)
  $half2H = [Math]::Max(1, $ch - $half2Y)
  $half2 = New-Object System.Drawing.Rectangle (0), $half2Y, $cw, $half2H
  $b2 = New-Object System.Drawing.Drawing2D.LinearGradientBrush $half2, $midC, $botC, 90
  $g.FillRectangle($b2, $half2)
  $b2.Dispose()
  if ($srcBmp -ne $null) {
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.PixelOffsetMode  = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.DrawImage($srcBmp, $rect, $srcRect, [System.Drawing.GraphicsUnit]::Pixel)
  }
  $g.Dispose()
  # texture noise: film grain / ground speckle. This is what gives a flat gradient
  # hundreds of distinct tones and stops it reading as a cartoon fill.
  $rnd = New-Object System.Random 1337
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $c = $bmp.GetPixel($x, $y)
      # stronger grain towards the bottom (ground), subtle at the top (sky)
      $depth = $y / [Math]::Max(1, $ch)
      $amp = [int](4 + (10 * $depth))
      $d = $rnd.Next(-$amp, $amp + 1)
      $r = [Math]::Max(0, [Math]::Min(255, $c.R + $d))
      $gg = [Math]::Max(0, [Math]::Min(255, $c.G + $d))
      $bb = [Math]::Max(0, [Math]::Min(255, $c.B + [int]($d * 0.8)))
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $r, $gg, $bb))
    }
  }
  return $bmp
}

$done = 0; $fallback = 0
foreach ($cameoName in $subject.Keys) {
  $dst = $byName[$cameoName]
  if (-not $dst) { continue }
  $ds = Get-Sheet $dst.Tex
  $cw = $dst.R - $dst.L; $ch = $dst.B - $dst.T
  $srcName = $subject[$cameoName]
  $src = $byName[$srcName]
  if ($src -and $src.Tex -match 'portrait') {
    $ss = Get-Sheet $src.Tex
    $pw = $src.R - $src.L; $ph = $src.B - $src.T
    $srcRect = New-Object System.Drawing.Rectangle $src.L, $src.T, $pw, $ph
    $cell = Render-Cell $cw $ch $ss.Bmp $srcRect
    $done++
  } else {
    $cell = Render-Cell $cw $ch $null $null
    $fallback++
  }
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) { $ds.Bmp.SetPixel($dst.L+$x, $dst.T+$y, $cell.GetPixel($x,$y)) } }
  $cell.Dispose()
}
"derived from portraits: $done   gradient-only fallback: $fallback"

# ---- fill any remaining blank area of these sheets with the gradient, so no cell is flat ----
foreach ($tex in @('ukr_ui_sci60.tga','ukr_ui_upg60.tga')) {
  if (-not $sheets.ContainsKey($tex)) { continue }
  $sh = $sheets[$tex]
  $cells = $imgs | Where-Object { $_.Tex -eq $tex }
  foreach ($c in $cells) {
    $cw = $c.R - $c.L; $ch = $c.B - $c.T
    $cell = Render-Cell $cw $ch $null $null
    for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) { $sh.Bmp.SetPixel($c.L+$x, $c.T+$y, $cell.GetPixel($x,$y)) } }
    $cell.Dispose()
  }
}

foreach ($tex in $sheets.Keys) {
  $p = Join-Path $texDir $tex
  Copy-Item $p (Join-Path $bkDir $tex) -Force -ErrorAction SilentlyContinue
  Write-Sheet $sheets[$tex] $p
  "   wrote $tex"
}
foreach ($s in $sheets.Values) { $s.Bmp.Dispose() }
'DONE'
