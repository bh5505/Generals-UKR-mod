# Fix-ChromeChevrons.ps1
# Two real defects in the control-bar chevron cells (found 2026-11-28 by eye at 5x zoom,
# FOR REVIEW\chrome-cells.png):
#
#   1. DUPLICATES: UkrCB_MinMax / UkrCB_MinMax_H / UkrCB_TglUp_In / UkrCB_TglUp_On are all the
#      SAME plain up-chevron plate. Four distinct controls showing one picture.
#   2. WRONG DIRECTION: UkrCB_TglDn_In / UkrCB_TglDn_On show an UP chevron. A "toggle down"
#      control that points up is a UI bug, not just a duplicate.
#
# The _Push states in the same sheet already use the right language: a clean, solid arrow on a
# plate. This re-renders the In/On/MinMax states in that same language so all of them read:
#   MinMax      -> double-headed (minimise / maximise) arrow
#   TglUp_*     -> single up chevron
#   TglDn_*     -> single DOWN chevron
# and each state is visually distinct (disabled dim, enabled lit, highlight warmer).
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-chrome-chevrons'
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
      $a = if ($div -eq 4) { $b[$o+3] } else { 255 }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $b[$o+2], $b[$o+1], $b[$o]))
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
    if ($div -eq 4) { $out.Add($c.A) }
  } }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

  # a beveled arrow drawn as a filled polygon; direction -1 = up, +1 = down
function Draw-Arrow($g, [double]$cx, [double]$cy, [double]$halfW, [double]$halfH, [int]$dir, $fill, $edge) {
  # Solid chevron whose stroke thickness is a fraction of the arrow's HEIGHT, so it can never
  # close into a diamond. Tip at tipY; the inner edge sits at tipY - dir*bandH.
  $bandH = $halfH * 0.62
  $tipY  = $cy + ($dir * $halfH)
  $backY = $cy - ($dir * $halfH)
  $pts = @(
    (New-Object System.Drawing.PointF ([float]$cx),            ([float]$tipY)),
    (New-Object System.Drawing.PointF ([float]($cx + $halfW)), ([float]$backY)),
    (New-Object System.Drawing.PointF ([float]($cx + $halfW)), ([float]($backY - ($dir * $bandH)))),
    (New-Object System.Drawing.PointF ([float]$cx),            ([float]($tipY - ($dir * $bandH)))),
    (New-Object System.Drawing.PointF ([float]($cx - $halfW)), ([float]($backY - ($dir * $bandH)))),
    (New-Object System.Drawing.PointF ([float]($cx - $halfW)), ([float]$backY))
  )
  $g.FillPolygon($fill, [System.Drawing.PointF[]]$pts)
  if ($edge) { $g.DrawPolygon($edge, [System.Drawing.PointF[]]$pts) }
}

function Render-ChevronCell([int]$cw, [int]$ch, [string]$kind, [string]$state) {
  $bmp = New-Object System.Drawing.Bitmap $cw, $ch
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $rect = New-Object System.Drawing.Rectangle 0, 0, $cw, $ch

  # plate per state - mirrors the _Push cells' look
  switch ($state) {
    'disabled'  { $topC=[System.Drawing.Color]::FromArgb(255,44,48,56);  $botC=[System.Drawing.Color]::FromArgb(255,26,29,34);  $ink=[System.Drawing.Color]::FromArgb(255,104,110,120) }
    'highlight' { $topC=[System.Drawing.Color]::FromArgb(255,74,90,110); $botC=[System.Drawing.Color]::FromArgb(255,40,50,62);  $ink=[System.Drawing.Color]::FromArgb(255,245,248,252) }
    'pressed'   { $topC=[System.Drawing.Color]::FromArgb(255,22,26,32);  $botC=[System.Drawing.Color]::FromArgb(255,44,52,62);  $ink=[System.Drawing.Color]::FromArgb(255,196,206,218) }
    default     { $topC=[System.Drawing.Color]::FromArgb(255,58,66,78);  $botC=[System.Drawing.Color]::FromArgb(255,32,38,46);  $ink=[System.Drawing.Color]::FromArgb(255,214,222,232) }
  }
  $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $topC, $botC, 90
  $g.FillRectangle($bg, $rect); $bg.Dispose()

  # bevel
  $light = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255,104,116,132)), 2
  $dark  = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255,18,22,28)), 2
  if ($state -eq 'pressed') { $tmp=$light; $light=$dark; $dark=$tmp }
  $g.DrawLine($light, 0, 0, $cw-1, 0); $g.DrawLine($light, 0, 0, 0, $ch-1)
  $g.DrawLine($dark, 0, $ch-1, $cw-1, $ch-1); $g.DrawLine($dark, $cw-1, 0, $cw-1, $ch-1)
  $light.Dispose(); $dark.Dispose()

  $inkBrush = New-Object System.Drawing.SolidBrush $ink
  $inkPen = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(150,0,0,0)), 1.0
  $cx = $cw / 2.0; $cy = $ch / 2.0
  $hw = [Math]::Min($cw * 0.22, $ch * 0.42)
  $hh = [Math]::Min($ch * 0.26, $cw * 0.24)

  switch ($kind) {
    'minmax' {
      # double-headed: two solid chevrons, spaced so the gap is unmistakable
      Draw-Arrow $g $cx ($cy - $hh*1.55) ($hw*0.80) ($hh*0.74) (-1) $inkBrush $inkPen
      Draw-Arrow $g $cx ($cy + $hh*1.55) ($hw*0.80) ($hh*0.74) (1)  $inkBrush $inkPen
    }
    'up'   { Draw-Arrow $g $cx $cy $hw $hh (-1) $inkBrush $inkPen }
    'down' { Draw-Arrow $g $cx $cy $hw $hh (1)  $inkBrush $inkPen }
  }
  $inkBrush.Dispose(); $inkPen.Dispose()
  $g.Dispose()
  return $bmp
}

# ---- locate the cells ----
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$sheetPath = Join-Path $texDir 'ukr_cb_small.tga'
Copy-Item $sheetPath (Join-Path $bkDir 'ukr_cb_small.tga') -Force
$sheet = Read-Sheet $sheetPath

# name -> (glyph, state)
$plan = @{
  'UkrCB_MinMax'    = @('minmax','enabled')
  'UkrCB_MinMax_H'  = @('minmax','highlight')
  'UkrCB_MinMax_P'  = @('minmax','pressed')
  'UkrCB_TglUp_In'  = @('up','disabled')
  'UkrCB_TglUp_On'  = @('up','enabled')
  'UkrCB_TglDn_In'  = @('down','disabled')
  'UkrCB_TglDn_On'  = @('down','enabled')
}
$n = 0
foreach ($im in ($imgs | Where-Object { $_.Tex -eq 'ukr_cb_small.tga' })) {
  if (-not $plan.ContainsKey($im.Name)) { continue }
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($cw -le 0 -or $ch -le 0) { continue }
  $kind = $plan[$im.Name][0]; $state = $plan[$im.Name][1]
  $cell = Render-ChevronCell $cw $ch $kind $state
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) {
    $sheet.Bmp.SetPixel($im.L+$x, $im.T+$y, $cell.GetPixel($x,$y)) } }
  $cell.Dispose()
  $n++
}
"chevron cells re-rendered: $n"
Write-Sheet $sheet $sheetPath
$sheet.Bmp.Dispose()
'DONE'
