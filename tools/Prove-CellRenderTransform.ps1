# Prove-CellRenderTransform.ps1
# Proves that "atlas cell  ==  stencil render" for cells that are ALREADY CORRECT.
# Only after that is demonstrated may the same transform be applied to a broken cell.
# Reports: exact-equal, mean abs diff, alpha stats, and background colour match.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root

function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off }
}
# returns RGBA bytes in IMAGE order (row 0 = top)
function Get-Rgba($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $out = New-Object 'byte[]' ($cw * $ch * 4)
  $k = 0
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = if ($img.Top) { $T + $y } else { $img.H - 1 - ($T + $y) }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      $out[$k] = $img.B[$o + 2]; $out[$k + 1] = $img.B[$o + 1]; $out[$k + 2] = $img.B[$o]
      $out[$k + 3] = if ($img.D -eq 4) { $img.B[$o + 3] } else { 255 }
      $k += 4
    }
  }
  return , $out
}
function Compare-Rgba([byte[]]$a, [byte[]]$b) {
  $n = [Math]::Min($a.Length, $b.Length)
  $sum = 0.0; $mx = 0; $neq = 0
  for ($i = 0; $i -lt $n; $i++) {
    $d = [Math]::Abs([int]$a[$i] - [int]$b[$i])
    if ($d -ne 0) { $neq++ }
    if ($d -gt $mx) { $mx = $d }
    $sum += $d
  }
  [pscustomobject]@{
    Mean = [Math]::Round($sum / $n, 4); Max = $mx
    PctDiff = [Math]::Round(100.0 * $neq / $n, 2); N = $n
  }
}
function AlphaStats([byte[]]$a) {
  $mn = 255; $mx = 0; $z = 0; $n = 0
  for ($i = 3; $i -lt $a.Length; $i += 4) { $v = $a[$i]; if ($v -lt $mn) { $mn = $v }; if ($v -gt $mx) { $mx = $v }; if ($v -eq 0) { $z++ }; $n++ }
  [pscustomobject]@{ Min = $mn; Max = $mx; ZeroPct = [Math]::Round(100.0 * $z / $n, 1) }
}

$texDir = Join-Path $root 'mod\uk\Art\Textures'
$rdir = Join-Path $root 'mod\work\ui\render\stencil'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$imgs = @{}; $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4] }
    if ($ln -match '^\s*End\s*$') { $imgs[$cur.Name] = [pscustomobject]$cur; $cur = $null }
  }
}
$cache = @{}
function CellRgba([string]$name) {
  $im = $imgs[$name]; if (-not $im) { return $null }
  if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
  Get-Rgba $cache[$im.Tex] $im.L $im.T $im.R $im.B
}
function RenderRgba([string]$name, [int]$sz) {
  $p = Join-Path $rdir ('{0}_{1}.tga' -f $name, $sz)
  if (-not (Test-Path $p)) { return $null }
  $r = Read-Tga $p
  Get-Rgba $r 0 0 $r.W $r.H
}

# cells the duplicate gate says are DISTINCT (i.e. presumed correct) and have a same-named render
$controls = @('UkrPortrait_Bober', 'UkrPortrait_ReconDrone', 'UkrPortrait_Liutyi', 'UkrPortrait_ArmourPlant',
  'UkrPortrait_Airfield', 'UkrPortrait_MiG', 'UkrPortrait_Abrams', 'UkrSUInflatableHimars')
'=== CONTROL: atlas cell vs its own stencil render (these cells are not reported as duplicates) ==='
'{0,-26} {1,-6} {2,8} {3,5} {4,9}  {5}' -f 'cell', 'px', 'meanDiff', 'max', 'pctDiff', 'alpha(cell)'
foreach ($n in $controls) {
  foreach ($sz in 120, 60) {
    $c = CellRgba $n; $r = RenderRgba $n $sz
    if (-not $c -or -not $r) { '{0,-26} {1,-6} (no cell or no render)' -f $n, $sz; continue }
    if ($c.Length -ne $r.Length) { '{0,-26} {1,-6} size mismatch cell={2} render={3}' -f $n, $sz, ($c.Length / 4), ($r.Length / 4); continue }
    $d = Compare-Rgba $c $r; $a = AlphaStats $c
    '{0,-26} {1,-6} {2,8} {3,5} {4,8}%  min={5} max={6} zero={7}%' -f $n, $sz, $d.Mean, $d.Max, $d.PctDiff, $a.Min, $a.Max, $a.ZeroPct
  }
}

''
'=== the cells a fix would overwrite: what do they hold NOW, and what would they become? ==='
$targets = @(
  @('UkrPortrait_Himars', 'UkrPortrait_Himars_120'),
  @('UkrPortrait_HimarsMobile', 'UkrPortrait_HimarsMobile_120'),
  @('UkrPortrait_ControlledMine', 'UkrPortrait_ControlledMine_120'),
  @('UkrPortrait_RebuildSite', 'UkrPortrait_RebuildSite_120'),
  @('UkrPortrait_Volunteer', 'UkrPortrait_Volunteer_120'),
  @('UkrPortrait_Mobilisation', 'UkrPortrait_Mobilisation_120')
)
'{0,-28} {1,-28} {2,8} {3,5} {4,9}' -f 'cell', 'candidate render', 'meanDiff', 'max', 'pctDiff'
foreach ($t in $targets) {
  $c = CellRgba $t[0]; $r = RenderRgba $t[1] 120
  if (-not $c -or -not $r) { '{0,-28} {1,-28} MISSING' -f $t[0], $t[1]; continue }
  $d = Compare-Rgba $c $r
  '{0,-28} {1,-28} {2,8} {3,5} {4,8}%' -f $t[0], $t[1], $d.Mean, $d.Max, $d.PctDiff
}
