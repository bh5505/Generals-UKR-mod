# R04-SideBySide.ps1 - build ONE review PNG: for each row, [shipped cell] | [stencil cell] | [render cell]
# so the quality question is answered by looking, not by a metric. All three at the same 60x48 scale.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures',
  [string]$StencilDir = 'mod\work\ui\render\stencil',
  [string]$RenderDir = 'mod\work\ui\render\r04trial',
  [string]$RenderSuffix = '_60',
  [string]$Pairs = 'UkrSURebel=B_rebel,UkrSUSaboteur=B_saboteur,UkrSUWorker=B_worker,UkrSUHijacker=B_hijacker,UkrSAScout=C_scout,UkrSUGPS01=C_spy,UkrSASpGunship=C_liutyi,UkrSUScudLauncher=A_artillery,UkrSUHeadquarters=D_cmdhq,UkrSUPalace=D_palace,UkrSNMig=E_mig',
  [string]$Out = 'FOR REVIEW\r04-TEST-sidebyside.png',
  [int]$Scale = 5
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function ReadTgaTop([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $d = [int]($b[16] / 8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $px = New-Object 'System.Drawing.Color[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = $y
    if (-not $top) { $sy = $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + (($sy * $w) + $x) * $d
      $px[$y * $w + $x] = [System.Drawing.Color]::FromArgb(255, $b[$o+2], $b[$o+1], $b[$o])
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

$rects = @{}; $cur = $null
foreach ($line in [IO.File]::ReadLines($IniPath)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 } }
  elseif ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4] }
    elseif ($line -match '^\s*End') { $rects[$cur.n]=$cur; $cur=$null }
  }
}
$sheets = @{}
$rows = @($Pairs -split ',' | Where-Object { $_ })
$colW = 60 * $Scale + 8
$colH = 48 * $Scale + 22
$bmp = New-Object System.Drawing.Bitmap -ArgumentList (($colW * 3) + 70), (($colH * $rows.Count) + 26)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255, 14, 15, 18))
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$fbig = New-Object System.Drawing.Font -ArgumentList 'Consolas', 11
$br = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 215, 215, 220))
$hdr = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255, 255, 210, 90))
$g.DrawString('cell', $fbig, $hdr, 6, 4)
$g.DrawString('SHIPPED (Grok painted)', $fbig, $hdr, 76, 4)
$g.DrawString('STENCIL (project SVG language)', $fbig, $hdr, 76 + $colW, 4)
$g.DrawString('W3D RENDER (new knobs)', $fbig, $hdr, 76 + $colW * 2, 4)

function DrawCellFromSheet([string]$name, [int]$px, [int]$py) {
  if (-not $rects.ContainsKey($name)) { return }
  $im = $rects[$name]
  if (-not $sheets.ContainsKey($im.tex)) { $sheets[$im.tex] = ReadTgaTop (Join-Path $TexDir $im.tex) }
  $s = $sheets[$im.tex]
  $cw = $im.r - $im.l; $ch = $im.b - $im.t
  for ($y = 0; $y -lt $ch; $y++) { for ($x = 0; $x -lt $cw; $x++) {
    $c = $s.Px[($im.t+$y)*$s.W + ($im.l+$x)]
    $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $c), ($px + $x*$Scale), ($py + $y*$Scale), $Scale, $Scale)
  } }
}
function DrawTga([string]$path, [int]$px, [int]$py) {
  if (-not (Test-Path $path)) { return }
  $s = ReadTgaTop $path
  for ($y = 0; $y -lt $s.H; $y++) { for ($x = 0; $x -lt $s.W; $x++) {
    $c = $s.Px[$y*$s.W+$x]
    $g.FillRectangle((New-Object System.Drawing.SolidBrush -ArgumentList $c), ($px + $x*$Scale), ($py + $y*$Scale), $Scale, $Scale)
  } }
}
function DrawPng([string]$path, [int]$px, [int]$py) {
  if (-not (Test-Path $path)) { return }
  $im = [System.Drawing.Bitmap]::new($path)
  $g.DrawImage($im, $px, $py, 60*$Scale, 48*$Scale)
  $im.Dispose()
}

$ri = 0
foreach ($r in $rows) {
  $kv = $r -split '='
  $name = $kv[0]; $rname = ''
  if ($kv.Count -gt 1) { $rname = $kv[1] }
  $y = 26 + $ri * $colH
  $g.DrawString($name, $font, $br, 4, $y + 40)
  DrawCellFromSheet $name 74 $y
  DrawTga (Join-Path $StencilDir ($name + '_60.tga')) (74 + $colW) $y
  if ($rname) { DrawPng (Join-Path $RenderDir ($rname + $RenderSuffix + '.png')) (74 + $colW * 2) $y }
  $ri++
}
$g.Dispose()
$d = Split-Path $Out -Parent
if ($d -and -not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$kb = [int]((Get-Item $Out).Length / 1024)
$bmp.Dispose()
Write-Host ('side-by-side -> ' + $Out + ' (' + $kb + ' KB)')
