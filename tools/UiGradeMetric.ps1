# UiGradeMetric.ps1 - measured tone statistics for cameo rects.
#
# Why: "match the grade of the base game's 60x48 cameos" is only checkable if the numbers
# are printed. This prints mean luminance, mean HSV saturation, luminance standard deviation
# (contrast) and the mean RGB for:
#   base    - every rect in mod\work\ui\manifest.tsv, cropped from the shipped base pages
#   ukr     - the same cell positions on our packed sheet (ukr_ui_cameos.tga)
#   sheet   - any extra sheet passed with -Sheet (cells read from -SheetManifest order)
#
# Pure ASCII. No writes except stdout.
param(
  [string]$TexDir  = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$Manifest = 'C:\Users\libby\Default Project\mod\work\ui\manifest.tsv',
  [string]$UkrSheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga',
  [int]$CellsPerRow = 8
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

function MeasureRect($img, [int]$l, [int]$t, [int]$r, [int]$b) {
  $n = 0; $sl = 0.0; $ss = 0.0; $sr = 0.0; $sg = 0.0; $sb = 0.0
  $ls = New-Object System.Collections.Generic.List[double]
  for ($y = $t; $y -lt $b; $y++) {
    if ($y -lt 0 -or $y -ge $img.H) { continue }
    for ($x = $l; $x -lt $r; $x++) {
      if ($x -lt 0 -or $x -ge $img.W) { continue }
      $c = $img.Px[$y * $img.W + $x]
      if ((UA $c) -eq 0) { continue }
      $rr = [double](UR $c); $gg = [double](UG $c); $bb = [double](UB $c)
      $luma = 0.299 * $rr + 0.587 * $gg + 0.114 * $bb
      $mx = [Math]::Max($rr, [Math]::Max($gg, $bb))
      $mn = [Math]::Min($rr, [Math]::Min($gg, $bb))
      $sat = if ($mx -le 0) { 0.0 } else { ($mx - $mn) / $mx }
      $sl += $luma; $ss += $sat; $sr += $rr; $sg += $gg; $sb += $bb
      $ls.Add($luma)
      $n++
    }
  }
  if ($n -eq 0) { return $null }
  $mean = $sl / $n
  $var = 0.0
  foreach ($v in $ls) { $var += ($v - $mean) * ($v - $mean) }
  $sd = [Math]::Sqrt($var / $n)
  return @{
    N = $n; L = $mean; S = $ss / $n; SD = $sd
    R = $sr / $n; G = $sg / $n; B = $sb / $n
  }
}

$rows = @()
foreach ($line in [System.IO.File]::ReadLines($Manifest)) {
  if ($line -match '^name') { continue }
  $p = $line -split "`t"
  if ($p.Count -lt 11) { continue }
  $rows += [pscustomobject]@{
    Name = $p[0]; Texture = $p[1]; TW = [int]$p[2]; TH = [int]$p[3]
    L = [int]$p[4]; T = [int]$p[5]; R = [int]$p[6]; B = [int]$p[7]
    W = [int]$p[8]; H = [int]$p[9]
  }
}

$cache = @{}
$ukr = $null
if (Test-Path $UkrSheet) { $ukr = ReadTga $UkrSheet }

$out = @()
$i = 0
foreach ($r in $rows) {
  if (-not $cache.ContainsKey($r.Texture)) {
    $path = Join-Path $TexDir $r.Texture
    if (Test-Path $path) { $cache[$r.Texture] = ReadTga $path } else { $cache[$r.Texture] = $null }
  }
  $src = $cache[$r.Texture]
  $bm = $null
  if ($null -ne $src) { $bm = MeasureRect $src $r.L $r.T $r.R $r.B }
  # ukr sheet: cells packed on the 62/50 pitch, 8 per row, inserted in manifest order
  $um = $null
  if ($null -ne $ukr) {
    $col = $i % $CellsPerRow
    $row = [int][Math]::Floor($i / $CellsPerRow)
    $dx = 1 + $col * 62; $dy = 1 + $row * 50
    $um = MeasureRect $ukr $dx $dy ($dx + $r.W) ($dy + $r.H)
  }
  $out += [pscustomobject]@{
    Name = $r.Name
    BaseL = if ($bm) { [Math]::Round($bm.L, 1) } else { '' }
    BaseS = if ($bm) { [Math]::Round($bm.S, 3) } else { '' }
    BaseSD = if ($bm) { [Math]::Round($bm.SD, 1) } else { '' }
    UkrL = if ($um) { [Math]::Round($um.L, 1) } else { '' }
    UkrS = if ($um) { [Math]::Round($um.S, 3) } else { '' }
    UkrSD = if ($um) { [Math]::Round($um.SD, 1) } else { '' }
  }
  $i++
}
$out | Format-Table -AutoSize | Out-String -Width 200

$bL = ($out | Where-Object { $_.BaseL -ne '' } | ForEach-Object { [double]$_.BaseL })
$bS = ($out | Where-Object { $_.BaseS -ne '' } | ForEach-Object { [double]$_.BaseS })
$bD = ($out | Where-Object { $_.BaseSD -ne '' } | ForEach-Object { [double]$_.BaseSD })
$uL = ($out | Where-Object { $_.UkrL -ne '' } | ForEach-Object { [double]$_.UkrL })
$uS = ($out | Where-Object { $_.UkrS -ne '' } | ForEach-Object { [double]$_.UkrS })
$uD = ($out | Where-Object { $_.UkrSD -ne '' } | ForEach-Object { [double]$_.UkrSD })

function Stat($arr, [string]$label) {
  $m = ($arr | Measure-Object -Average).Average
  $mn = ($arr | Measure-Object -Minimum).Minimum
  $mx = ($arr | Measure-Object -Maximum).Maximum
  return "$label mean=$([Math]::Round($m,2)) min=$([Math]::Round($mn,2)) max=$([Math]::Round($mx,2))"
}
''
Stat $bL 'base luma   '
Stat $bS 'base sat    '
Stat $bD 'base contrast'
Stat $uL 'ukr  luma   '
Stat $uS 'ukr  sat    '
Stat $uD 'ukr  contrast'
