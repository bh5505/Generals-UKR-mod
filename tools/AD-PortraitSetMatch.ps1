# AD-PortraitSetMatch.ps1 - measure the background plate of every shipped general portrait.
#
# WHY: AD-ZelenskyPhoto.ps1 gates on an "annulus floor 20 (Hrom 31.6 / Melnyk 43.4)" that was
# written into a comment, never re-measured. A gate whose threshold nobody re-checks is a gate that
# quietly stops meaning anything. This measures the SHIPPED files so the threshold is evidence.
#
# Measures, for each portrait: the corner patches (16px), the centre 30% box, and the background
# annulus at r 0.75..0.98 of a centred ellipse - in the ART region (native size), not the canvas.
#
# ASCII only. No INI, no writes. Read-only measurement.
param(
  [string]$Dir = '',
  [int]$Canvas = 0,      # 0 = measure at the art size implied by the name (_48 -> 48, _192 -> 192)
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$root = Split-Path $PSScriptRoot -Parent
if (-not $Dir) { $Dir = Join-Path $root 'mod\uk\Art\Textures' }

function Get-Lum($c) { return 0.2126 * $c.R + 0.7152 * $c.G + 0.0722 * $c.B }

function Read-Tga32([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $j = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j + 3], [int]$b[$j + 2], [int]$b[$j + 1], [int]$b[$j]))
    }
  }
  return $bmp
}

function Measure-Annulus([System.Drawing.Bitmap]$bmp, [int]$size) {
  $cx = $size / 2.0; $cy = $size / 2.0
  $s = 0.0; $n = 0
  for ($y = 0; $y -lt $size; $y++) {
    for ($x = 0; $x -lt $size; $x++) {
      $dx = ($x - $cx) / $cx; $dy = ($y - $cy) / $cy
      $r = [Math]::Sqrt($dx * $dx + $dy * $dy)
      if ($r -ge 0.75 -and $r -le 0.98) { $s += (Get-Lum $bmp.GetPixel($x, $y)); $n++ }
    }
  }
  return ($s / $n)
}

function Measure-Set([System.Drawing.Bitmap]$bmp, [int]$size, [int]$patch) {
  $pts = @(@{ n = 'TL'; x = 0; y = 0 }, @{ n = 'TR'; x = ($size - $patch); y = 0 }, @{ n = 'BL'; x = 0; y = ($size - $patch) }, @{ n = 'BR'; x = ($size - $patch); y = ($size - $patch) })
  $lums = @()
  foreach ($p in $pts) {
    $s = 0.0; $n = 0
    for ($y = $p.y; $y -lt ($p.y + $patch); $y++) {
      for ($x = $p.x; $x -lt ($p.x + $patch); $x++) { $s += (Get-Lum $bmp.GetPixel($x, $y)); $n++ }
    }
    $lums += ($s / $n)
  }
  $mn = ($lums | Measure-Object -Minimum).Minimum
  $mx = ($lums | Measure-Object -Maximum).Maximum
  $cs = 0.0; $cn = 0
  $c0 = [int]($size * 0.35); $c1 = [int]($size * 0.65)
  for ($y = $c0; $y -lt $c1; $y++) { for ($x = $c0; $x -lt $c1; $x++) { $cs += (Get-Lum $bmp.GetPixel($x, $y)); $cn++ } }
  return @{ Avg = (($lums | Measure-Object -Average).Average); Spread = ($mx - $mn); Min = $mn; Max = $mx; Centre = ($cs / $cn) }
}

if ($SelfTest) {
  '=== SELF-TEST: the annulus measure must separate a lit plate from a cut-out ==='
  $lit = New-Object System.Drawing.Bitmap(192, 192)
  for ($y = 0; $y -lt 192; $y++) { for ($x = 0; $x -lt 192; $x++) { $lit.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 40, 42, 46)) } }
  $cut = New-Object System.Drawing.Bitmap(192, 192)
  for ($y = 0; $y -lt 192; $y++) { for ($x = 0; $x -lt 192; $x++) { $cut.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 2, 2, 3)) } }
  $al = Measure-Annulus $lit 192
  $ac = Measure-Annulus $cut 192
  '  lit plate  annulus={0,6:N2}  -> above floor 20 : {1}' -f $al, ($al -ge 20)
  '  cut-out    annulus={0,6:N2}  -> above floor 20 : {1}' -f $ac, ($ac -ge 20)
  $ok = (($al -ge 20) -and (-not ($ac -ge 20)))
  $lit.Dispose(); $cut.Dispose()
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

'=== shipped general portraits - background plate ==='
'{0,-26} {1,10} {2,8} {3,8} {4,8}' -f 'file', 'canvas', 'annulus', 'cornerAvg', 'spread'
$rows = @()
foreach ($f in (Get-ChildItem $Dir -Filter '*Portrait*.tga' | Sort-Object Name)) {
  $bmp = Read-Tga32 $f.FullName
  $cw = $bmp.Width; $ch = $bmp.Height
  # art region: named _48 -> 48 on a 64 canvas (at 0,0); _192 -> 192 on 256; bare -> native
  $art = $cw
  if ($f.Name -match '_48\.tga$') { $art = 48 }
  elseif ($f.Name -match '_192\.tga$') { $art = 192 }
  if ($art -gt $cw) { $art = $cw }
  # crop the art region so the edge-clamp pad cannot flatter the numbers
  $crop = New-Object System.Drawing.Bitmap($art, $art)
  for ($y = 0; $y -lt $art; $y++) { for ($x = 0; $x -lt $art; $x++) { $crop.SetPixel($x, $y, $bmp.GetPixel($x, $y)) } }
  $patch = [int]([Math]::Max(4, [Math]::Round($art / 12.0)))
  $m = Measure-Set $crop $art $patch
  $an = Measure-Annulus $crop $art
  '{0,-26} {1,10} {2,8:N2} {3,8:N2} {4,8:N2}' -f $f.Name, ("{0}x{1}/art{2}" -f $cw, $ch, $art), $an, $m.Avg, $m.Spread
  $rows += [pscustomobject]@{ File = $f.Name; Ann = $an; Avg = $m.Avg }
  $crop.Dispose(); $bmp.Dispose()
}
''
'--- summary by role ---'
foreach ($r in @('Hrom', 'Melnyk', 'Zelensky')) {
  $pat = $r + '*'
  $sub = @($rows | Where-Object { $_.File -like $pat })
  if ($sub.Count -gt 0) {
    $a = ($sub | Measure-Object -Property Ann -Average).Average
    '{0,-10} portraits={1} annulusAvg={2:N2}' -f $r, $sub.Count, $a
  }
}
