# Scan-AtlasVsRender.ps1 - how many atlas cells are byte-exact to their same-named stencil render?
# Determines whether pasting renders into a cell is a safe, consistent fix or a stylistic rewrite.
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
  $n = [Math]::Min($a.Length, $b.Length); if ($n -eq 0) { return -1 }
  $s = 0.0; for ($i = 0; $i -lt $n; $i++) { $s += [Math]::Abs([int]$a[$i] - [int]$b[$i]) }
  return [Math]::Round($s / $n, 2)
}
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$rdir = Join-Path $root 'mod\work\ui\render\stencil'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$imgs = @(); $cur = $null
foreach ($ln in [System.IO.File]::ReadAllLines($ini, [System.Text.Encoding]::UTF8)) {
  if ($ln -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $Matches[1]; Tex = ''; L = 0; T = 0; R = 0; B = 0 }; continue }
  if ($cur) {
    if ($ln -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $Matches[1] }
    if ($ln -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$Matches[1]; $cur.T = [int]$Matches[2]; $cur.R = [int]$Matches[3]; $cur.B = [int]$Matches[4] }
    if ($ln -match '^\s*End\s*$') { $imgs += [pscustomobject]$cur; $cur = $null }
  }
}
$cache = @{}
$exact = 0; $near = 0; $far = 0; $none = 0; $rows = @()
foreach ($im in $imgs) {
  if ($im.Tex -notmatch '^ukr_ui_(portraits|cameos|sci60|upg60)\.tga$') { continue }
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  $rp = Join-Path $rdir ('{0}_{1}.tga' -f $im.Name, $cw)
  if (-not (Test-Path $rp)) { $none++; continue }
  if (-not $cache.ContainsKey($im.Tex)) { $cache[$im.Tex] = Read-Tga (Join-Path $texDir $im.Tex) }
  $c = Get-Rgba $cache[$im.Tex] $im.L $im.T $im.R $im.B
  $r0 = Read-Tga $rp
  if ($r0.W -ne $cw -or $r0.H -ne $ch) { $none++; continue }
  $r = Get-Rgba $r0 0 0 $r0.W $r0.H
  $d = MeanDiff $c $r
  $cls = if ($d -eq 0) { 'EXACT' } elseif ($d -lt 3) { 'NEAR' } else { 'FAR' }
  switch ($cls) { 'EXACT' { $exact++ } 'NEAR' { $near++ } 'FAR' { $far++ } }
  $rows += [pscustomobject]@{ Name = $im.Name; Sz = $cw; Diff = $d; Class = $cls }
}
'=== atlas cell vs same-named stencil render ==='
'exact (byte-identical): {0}' -f $exact
'near  (mean diff < 3)  : {0}' -f $near
'far   (mean diff >= 3) : {0}' -f $far
'no same-named render   : {0}' -f $none
''
'--- EXACT cells (proves the pipeline) ---'
($rows | Where-Object { $_.Class -eq 'EXACT' } | ForEach-Object { '   {0,-32} {1,3}px' -f $_.Name, $_.Sz })
''
'--- NEAR cells ---'
($rows | Where-Object { $_.Class -eq 'NEAR' } | ForEach-Object { '   {0,-32} {1,3}px diff={2}' -f $_.Name, $_.Sz, $_.Diff })
''
'--- FAR cells (atlas holds a different vintage of art than the render) ---'
($rows | Where-Object { $_.Class -eq 'FAR' } | Sort-Object Diff | ForEach-Object { '   {0,-32} {1,3}px diff={2}' -f $_.Name, $_.Sz, $_.Diff })
