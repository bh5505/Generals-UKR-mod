# Identify-WrongCell.ps1 - for a duplicated pair, which cell holds the OTHER object's art?
# cell(X) is compared to render(X) and render(Other). A large margin toward render(Other)
# means the cell literally carries the wrong subject.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root
function Read-Tga([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $d = [int]($b[16] / 8); $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  [pscustomobject]@{ B = $b; W = $w; H = $h; D = $d; Top = $top; Off = $off }
}
function Get-Rgba($img, [int]$L, [int]$T, [int]$R, [int]$Bt) {
  $cw = $R - $L; $ch = $Bt - $T
  $out = New-Object 'byte[]' ($cw * $ch * 4); $k = 0
  for ($y = 0; $y -lt $ch; $y++) {
    $sy = if ($img.Top) { $T + $y } else { $img.H - 1 - ($T + $y) }
    for ($x = 0; $x -lt $cw; $x++) {
      $o = $img.Off + (($sy * $img.W) + ($L + $x)) * $img.D
      $out[$k] = $img.B[$o + 2]; $out[$k + 1] = $img.B[$o + 1]; $out[$k + 2] = $img.B[$o]
      $out[$k + 3] = if ($img.D -eq 4) { $img.B[$o + 3] } else { 255 }; $k += 4
    }
  }
  return , $out
}
function MeanDiff([byte[]]$a, [byte[]]$b) {
  if ($a.Length -ne $b.Length) { return -1 }
  $s = 0.0; for ($i = 0; $i -lt $a.Length; $i++) { $s += [Math]::Abs([int]$a[$i] - [int]$b[$i]) }
  return [Math]::Round($s / $a.Length, 2)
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
function CellRgba([string]$n) {
  $im = $imgs[$n]; if (-not $im) { return $null }
  if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
  Get-Rgba $cache[$im.Tex] $im.L $im.T $im.R $im.B
}
function RendRgba([string]$n, [int]$sz) {
  $p = Join-Path $rdir ('{0}_{1}.tga' -f $n, $sz)
  if (-not (Test-Path $p)) { return $null }
  $r = Read-Tga $p; Get-Rgba $r 0 0 $r.W $r.H
}

$pairs = @(
  @('UkrPortrait_Himars', 'UkrPortrait_HimarsMobile'),
  @('UkrPortrait_ControlledMine', 'UkrPortrait_RebuildSite'),
  @('UkrPortrait_Volunteer', 'UkrPortrait_Mobilisation'),
  @('UkrSUHeadquarters', 'UkrSUPalace'),
  @('UkrSNMig', 'UkrSSMigArmor'),
  @('ukr_sci_repair', 'ukr_act_repair')
)
foreach ($p in $pairs) {
  $a = $p[0]; $b = $p[1]
  $ca = CellRgba $a; $cb = CellRgba $b
  $sz = [int][Math]::Sqrt($ca.Length / 4)   # not used; size taken from render instead
  ''
  '=== pair: {0}  =  {1}' -f $a, $b
  foreach ($n in $p) {
    $c = CellRgba $n
    $w = [int]([Math]::Sqrt($c.Length / 4 * (120.0 / 96.0) * (120.0 / 96.0)))
    # derive true dims from the render set instead of guessing
    $own = $null; $other = $null
    foreach ($s in 120, 60) {
      $r = RendRgba $n $s
      if ($r -and $r.Length -eq $c.Length) { $own = @{ S = $s; D = $r } }
      $o = if ($n -eq $a) { $b } else { $a }
      $r2 = RendRgba $o $s
      if ($r2 -and $r2.Length -eq $c.Length) { $other = @{ S = $s; D = $r2 } }
    }
    if (-not $own) { '   {0,-28} (no size-matched own render)' -f $n; continue }
    $dOwn = MeanDiff $c $own.D
    $dOth = -1
    if ($other) { $dOth = MeanDiff $c $other.D }
    $verdict = 'no comparable sibling render'
    if ($dOth -ge 0) {
      $verdict = 'CLOSER TO SIBLING -> holds wrong subject?'
      if ($dOwn -le $dOth) { $verdict = 'consistent with OWN subject' }
    }
    '   {0,-28} {1,3}px  vsOwn={2,6}  vsOther({3})={4,6}  -> {5}' -f $n, $own.S, $dOwn, $o, $dOth, $verdict
  }
}
