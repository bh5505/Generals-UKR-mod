# Fix-ChromeButtons.ps1
# 34 control-bar buttons are BLANK (1 colour = the whole cell is one flat fill). They are the
# buttons along the bottom of the screen: options, chat, beacon, worker, general, attack,
# minimise, the two toggles, queue slot and selection frame. Draw real glyphs on a steel plate
# with a bevel, in the four states (enabled / highlight / pushed / disabled).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-chrome'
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

function Get-State([string]$n) {
  if ($n -match '_I$') { return 'disabled' }
  if ($n -match '_H$') { return 'highlight' }
  if ($n -match '_P$') { return 'pushed' }
  if ($n -match '_E$') { return 'enabled' }
  return 'enabled'
}
function Get-Glyph([string]$n) {
  $b = $n -replace '^UkrCB_','' -replace '_[IHP]$','' -replace '_E$',''
  switch -Regex ($b) {
    'Options'   { return 'gear' }
    'Chat'      { return 'envelope' }
    'Beacon'    { return 'flag' }
    'Worker'    { return 'helmet' }
    'General'   { return 'star' }
    'UAttack'   { return 'arrows' }
    'MinMax'    { return 'chevron' }
    'TglUp'     { return 'chevUp' }
    'TglDn'     { return 'chevDown' }
    'Queue'     { return 'stack' }
    'EmptyFrame'{ return 'frame' }
    default     { return 'square' }
  }
}

function Draw-Chrome([int]$cw, [int]$ch, [string]$glyph, [string]$state) {
  $bmp = New-Object System.Drawing.Bitmap $cw, $ch
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
  $rect = New-Object System.Drawing.Rectangle (0), (0), $cw, $ch

  # plate colours per state
  switch ($state) {
    'disabled'  { $topC=[System.Drawing.Color]::FromArgb(255,38,42,48);  $botC=[System.Drawing.Color]::FromArgb(255,22,25,29); $lineC=[System.Drawing.Color]::FromArgb(255,60,66,74); $ink=[System.Drawing.Color]::FromArgb(255,92,98,106) }
    'highlight' { $topC=[System.Drawing.Color]::FromArgb(255,62,78,96);  $botC=[System.Drawing.Color]::FromArgb(255,34,44,56); $lineC=[System.Drawing.Color]::FromArgb(255,255,213,0); $ink=[System.Drawing.Color]::FromArgb(255,240,244,248) }
    'pushed'    { $topC=[System.Drawing.Color]::FromArgb(255,24,30,38);  $botC=[System.Drawing.Color]::FromArgb(255,44,54,66); $lineC=[System.Drawing.Color]::FromArgb(255,140,160,180); $ink=[System.Drawing.Color]::FromArgb(255,200,210,220) }
    default     { $topC=[System.Drawing.Color]::FromArgb(255,52,60,70);  $botC=[System.Drawing.Color]::FromArgb(255,28,34,42); $lineC=[System.Drawing.Color]::FromArgb(255,110,124,140); $ink=[System.Drawing.Color]::FromArgb(255,226,232,240) }
  }
  $bg = New-Object System.Drawing.Drawing2D.LinearGradientBrush $rect, $topC, $botC, 90
  $g.FillRectangle($bg, $rect); $bg.Dispose()

  # bevel: light top/left, dark bottom/right (inverted when pushed)
  $thick = if ($cw -ge 30) { 2 } else { 1 }
  $light = if ($state -eq 'pushed') { [System.Drawing.Color]::FromArgb(255,16,20,26) } else { [System.Drawing.Color]::FromArgb(255,96,110,126) }
  $dark  = if ($state -eq 'pushed') { [System.Drawing.Color]::FromArgb(255,110,126,144) } else { [System.Drawing.Color]::FromArgb(255,16,20,26) }
  $pLight = New-Object System.Drawing.Pen $light, $thick
  $pDark  = New-Object System.Drawing.Pen $dark, $thick
  $g.DrawLine($pLight, 0, 0, $cw-1, 0)
  $g.DrawLine($pLight, 0, 0, 0, $ch-1)
  $g.DrawLine($pDark, 0, $ch-1, $cw-1, $ch-1)
  $g.DrawLine($pDark, $cw-1, 0, $cw-1, $ch-1)
  $pLight.Dispose(); $pDark.Dispose()

  # glyph geometry, scaled to the cell
  $inkPen = New-Object System.Drawing.Pen $ink, ([Math]::Max(1.4, $cw/14.0))
  $inkBrush = New-Object System.Drawing.SolidBrush $ink
  $cx = $cw / 2.0; $cy = $ch / 2.0
  $r = [Math]::Min($cw, $ch) * 0.26
  switch ($glyph) {
    'gear' {
      for ($k = 0; $k -lt 8; $k++) {
        $a = $k * [Math]::PI / 4
        $x1 = $cx + [Math]::Cos($a) * $r * 0.72; $y1 = $cy + [Math]::Sin($a) * $r * 0.72
        $x2 = $cx + [Math]::Cos($a) * $r * 1.55; $y2 = $cy + [Math]::Sin($a) * $r * 1.55
        $g.DrawLine($inkPen, [float]$x1, [float]$y1, [float]$x2, [float]$y2)
      }
      $g.DrawEllipse($inkPen, [float]($cx-$r), [float]($cy-$r), [float]($r*2), [float]($r*2))
    }
    'envelope' {
      $g.DrawRectangle($inkPen, [float]($cx-$r*1.5), [float]($cy-$r), [float]($r*3), [float]($r*2))
      $g.DrawLine($inkPen, [float]($cx-$r*1.5), [float]($cy-$r), [float]$cx, [float]($cy+$r*0.2))
      $g.DrawLine($inkPen, [float]($cx+$r*1.5), [float]($cy-$r), [float]$cx, [float]($cy+$r*0.2))
    }
    'flag' {
      $px = $cx - $r*0.9
      $g.DrawLine($inkPen, [float]$px, [float]($cy-$r*1.5), [float]$px, [float]($cy+$r*1.5))
      $pts = @(
        (New-Object System.Drawing.PointF ([float]$px), ([float]($cy-$r*1.5))),
        (New-Object System.Drawing.PointF ([float]($px+$r*2.0)), ([float]($cy-$r*0.9))),
        (New-Object System.Drawing.PointF ([float]$px), ([float]($cy-$r*0.2)))
      )
      $g.FillPolygon($inkBrush, [System.Drawing.PointF[]]$pts)
    }
    'helmet' {
      $g.DrawArc($inkPen, [float]($cx-$r*1.4), [float]($cy-$r*1.2), [float]($r*2.8), [float]($r*2.4), 180, 180)
      $g.DrawLine($inkPen, [float]($cx-$r*1.8), [float]($cy+$r*0.2), [float]($cx+$r*1.8), [float]($cy+$r*0.2))
    }
    'star' {
      $pts = @()
      for ($k = 0; $k -lt 10; $k++) {
        $ang = -[Math]::PI/2 + $k * [Math]::PI/5
        $rad = if ($k % 2 -eq 0) { $r*1.6 } else { $r*0.7 }
        $pts += New-Object System.Drawing.PointF ([float]($cx + [Math]::Cos($ang)*$rad)), ([float]($cy + [Math]::Sin($ang)*$rad))
      }
      $g.FillPolygon($inkBrush, [System.Drawing.PointF[]]$pts)
    }
    'arrows' {
      $g.DrawLine($inkPen, [float]($cx-$r*1.4), [float]($cy-$r*0.7), [float]($cx+$r*1.2), [float]($cy-$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*0.4), [float]($cy-$r*1.3), [float]($cx+$r*1.2), [float]($cy-$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*0.4), [float]($cy-$r*0.1), [float]($cx+$r*1.2), [float]($cy-$r*0.7))
      $g.DrawLine($inkPen, [float]($cx-$r*1.4), [float]($cy+$r*0.7), [float]($cx+$r*1.2), [float]($cy+$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*0.4), [float]($cy+$r*0.1), [float]($cx+$r*1.2), [float]($cy+$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*0.4), [float]($cy+$r*1.3), [float]($cx+$r*1.2), [float]($cy+$r*0.7))
    }
    'chevron' {
      $g.DrawLine($inkPen, [float]($cx-$r*1.2), [float]($cy+$r*0.5), [float]$cx, [float]($cy-$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*1.2), [float]($cy+$r*0.5), [float]$cx, [float]($cy-$r*0.7))
    }
    'chevUp' {
      $g.DrawLine($inkPen, [float]($cx-$r*1.2), [float]($cy+$r*0.5), [float]$cx, [float]($cy-$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*1.2), [float]($cy+$r*0.5), [float]$cx, [float]($cy-$r*0.7))
    }
    'chevDown' {
      $g.DrawLine($inkPen, [float]($cx-$r*1.2), [float]($cy-$r*0.5), [float]$cx, [float]($cy+$r*0.7))
      $g.DrawLine($inkPen, [float]($cx+$r*1.2), [float]($cy-$r*0.5), [float]$cx, [float]($cy+$r*0.7))
    }
    'stack' {
      for ($k = 0; $k -lt 3; $k++) {
        $yy = $cy - $r + $k * $r * 0.85
        $g.DrawRectangle($inkPen, [float]($cx-$r*1.3), [float]$yy, [float]($r*2.6), [float]($r*0.55))
      }
    }
    'frame' {
      $len = $r * 1.1
      $off = $r * 1.5
      foreach ($sx in @(-1, 1)) {
        foreach ($sy in @(-1, 1)) {
          $xx = $cx + $sx * $off; $yy = $cy + $sy * $off
          $g.DrawLine($inkPen, [float]$xx, [float]$yy, [float]($xx - $sx*$len), [float]$yy)
          $g.DrawLine($inkPen, [float]$xx, [float]$yy, [float]$xx, [float]($yy - $sy*$len))
        }
      }
    }
    default {
      $g.DrawRectangle($inkPen, [float]($cx-$r), [float]($cy-$r), [float]($r*2), [float]($r*2))
    }
  }
  $inkPen.Dispose(); $inkBrush.Dispose()

  # state accent: a yellow tick line at the top for highlight, dark band for disabled
  if ($state -eq 'highlight') {
    $acc = New-Object System.Drawing.Pen ([System.Drawing.Color]::FromArgb(255,255,213,0)), ([Math]::Max(1,$thick))
    $g.DrawLine($acc, 2, $thick, $cw-3, $thick); $acc.Dispose()
  }
  if ($state -eq 'disabled') {
    $dim = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::FromArgb(60, 10, 12, 15))
    $g.FillRectangle($dim, $rect); $dim.Dispose()
  }
  $g.Dispose()

  # fine grain so the plate is not a flat fill either
  $rnd = New-Object System.Random 7919
  for ($y = 0; $y -lt $ch; $y++) {
    for ($x = 0; $x -lt $cw; $x++) {
      $c = $bmp.GetPixel($x, $y)
      $d = $rnd.Next(-3, 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255,
        [Math]::Max(0,[Math]::Min(255,$c.R+$d)),
        [Math]::Max(0,[Math]::Min(255,$c.G+$d)),
        [Math]::Max(0,[Math]::Min(255,$c.B+$d))))
    }
  }
  return $bmp
}

$chromeless = $imgs | Where-Object { $_.Tex -eq 'ukr_cb_small.tga' }
$sheet = Read-Sheet (Join-Path $texDir 'ukr_cb_small.tga')
Copy-Item (Join-Path $texDir 'ukr_cb_small.tga') (Join-Path $bkDir 'ukr_cb_small.tga') -Force

$n = 0
foreach ($im in $chromeless) {
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($cw -le 0 -or $ch -le 0) { continue }
  $glyph = Get-Glyph $im.Name
  $state = Get-State $im.Name
  $cell = Draw-Chrome $cw $ch $glyph $state
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) { $sheet.Bmp.SetPixel($im.L+$x, $im.T+$y, $cell.GetPixel($x,$y)) } }
  $cell.Dispose()
  $n++
}
"chrome buttons drawn: $n"
Write-Sheet $sheet (Join-Path $texDir 'ukr_cb_small.tga')
$sheet.Bmp.Dispose()
'DONE'
