# R04-CompareStyles.ps1 - for a set of MappedImage cells, compare the SHIPPED cell against the
# stencil-built cell and report colour count + per-cell hash. Decides, with numbers, which style
# the ship tree currently holds (painted illustration vs stencil).
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures',
  [string]$StencilDir = 'mod\work\ui\render\stencil',
  [string]$Names = ''
)
$ErrorActionPreference = 'Stop'

function ReadTgaTop([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $d = [int]($b[16] / 8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = $y
    if (-not $top) { $sy = $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + (($sy * $w) + $x) * $d
      $px[$y * $w + $x] = (255 -shl 24) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o]
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}
function Stats([object[]]$px) {
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  foreach ($v in $px) { if ($set.ContainsKey($v)) { $set[$v]++ } else { $set[$v] = 1 } }
  $top = 0; foreach ($k in $set.Keys) { if ($set[$k] -gt $top) { $top = $set[$k] } }
  return @{ C = $set.Count; Dom = [Math]::Round($top / $px.Count, 3) }
}

$rects = @{}; $cur = $null
foreach ($line in [IO.File]::ReadLines($IniPath)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n = $Matches[1]; tex=''; l=0;t=0;r=0;b=0 } }
  elseif ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4] }
    elseif ($line -match '^\s*End') { $rects[$cur.n]=$cur; $cur=$null }
  }
}
$sheets = @{}
foreach ($n in ($Names -split ',')) {
  if (-not $n) { continue }
  if (-not $rects.ContainsKey($n)) { '{0,-24} NO MAPPEDIMAGE' -f $n; continue }
  $im = $rects[$n]
  if (-not $sheets.ContainsKey($im.tex)) { $sheets[$im.tex] = ReadTgaTop (Join-Path $TexDir $im.tex) }
  $s = $sheets[$im.tex]
  $cw = $im.r - $im.l; $ch = $im.b - $im.t
  $px = New-Object 'object[]' ($cw * $ch)
  $i = 0
  for ($y = 0; $y -lt $ch; $y++) { for ($x = 0; $x -lt $cw; $x++) { $px[$i] = $s.Px[($im.t+$y)*$s.W + ($im.l+$x)]; $i++ } }
  $sh = Stats $px
  $stDesc = 'absent'
  $sp = Join-Path $StencilDir ($n + '_60.tga')
  if (Test-Path $sp) {
    $st = ReadTgaTop $sp
    $ss = Stats $st.Px
    # correlation-free comparison: fraction of pixels identical
    $same = 0
    $m = [Math]::Min($st.Px.Length, $px.Length)
    for ($k = 0; $k -lt $m; $k++) { if ($st.Px[$k] -eq $px[$k]) { $same++ } }
    $pct = [Math]::Round(100.0 * $same / $m, 1)
    $stDesc = ('{0}col/dom{1}  identical={2}%' -f $ss.C, $ss.Dom, $pct)
  }
  '{0,-24} shipped={1,4}col/dom{2,-6} stencil={3}' -f $n, $sh.C, $sh.Dom, $stDesc
}
