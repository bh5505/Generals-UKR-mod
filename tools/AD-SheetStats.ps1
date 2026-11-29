# AD-SheetStats.ps1 - whole-sheet statistics, cheap and decisive.
# Reports unique-colour count, luma histogram, and per-16px-tile luma mean/variance.
# A sheet that is genuinely covered in art has thousands of colours; a noise field has a
# few hundred plus a huge count of near-identical values.
# Pure ASCII, read-only.
param(
  [string]$Tex = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
  [string]$Out = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$p = if ([IO.Path]::IsPathRooted($Tex)) { $Tex } else { Join-Path $root $Tex }
$b = [IO.File]::ReadAllBytes($p)
$w = [int]$b[12] + 256*[int]$b[13]
$h = [int]$b[14] + 256*[int]$b[15]
$d = [int]($b[16]/8)
$top = [bool]($b[17] -band 0x20)
$off = 18
if ($b[1] -ne 0) { $off += $b[0]*4 }

$colours = New-Object 'System.Collections.Generic.HashSet[int]'
$alphas  = New-Object 'System.Collections.Generic.HashSet[int]'
$hist = New-Object 'int[]' 256
$sumL = 0.0; $sumL2 = 0.0
for ($y = 0; $y -lt $h; $y++) {
  $sy = if ($top) { $y } else { $h-1-$y }
  for ($x = 0; $x -lt $w; $x++) {
    $o = $off + (($sy*$w)+$x)*$d
    $r = $b[$o+2]; $g = $b[$o+1]; $bl = $b[$o]
    [void]$colours.Add((([int]$r -shl 16) -bor ([int]$g -shl 8) -bor [int]$bl))
    if ($d -eq 4) { [void]$alphas.Add([int]$b[$o+3]) }
    $l = 0.299*$r + 0.587*$g + 0.114*$bl
    $li = [int][Math]::Floor($l)
    if ($li -lt 0) { $li = 0 }
    if ($li -gt 255) { $li = 255 }
    $hist[$li]++
    $sumL += $l; $sumL2 += $l*$l
  }
}
$n = $w*$h
$mean = $sumL/$n
$sd = [Math]::Sqrt([Math]::Max(0, ($sumL2/$n) - $mean*$mean))
$distinctLums = @($hist | Where-Object { $_ -gt 0 }).Count

'{0}' -f (Split-Path $p -Leaf)
'  size            : {0}x{1}  bpp={2}  topdown={3}' -f $w,$h,($d*8),$top
'  unique colours  : {0}' -f $colours.Count
'  unique alphas   : {0}' -f $alphas.Count
'  luma mean / sd  : {0:N1} / {1:N1}' -f $mean, $sd
'  distinct luma   : {0}' -f $distinctLums
''
'  luma histogram (32 bins) :'
$bins = New-Object 'int[]' 32
for ($i = 0; $i -lt 256; $i++) { $bx = [int][Math]::Floor($i / 8); $bins[$bx] += $hist[$i] }
$mx = ($bins | Measure-Object -Maximum).Maximum
for ($i = 0; $i -lt 32; $i++) {
  $bar = ''
  $len = if ($mx -gt 0) { [int][Math]::Round(40.0*$bins[$i]/$mx) } else { 0 }
  if ($len -gt 0) { $bar = '#' * $len }
  '    {0,3}-{1,3} {2,9} {3}' -f ($i*8), ($i*8+7), $bins[$i], $bar
}
''
'  16px tile luma mean grid (rows=top):'
for ($ty = 0; $ty + 16 -le $h; $ty += 16) {
  $line = ''
  for ($tx = 0; $tx + 16 -le $w; $tx += 16) {
    $s = 0.0; $c = 0
    for ($y = $ty; $y -lt $ty+16; $y++) {
      $sy = if ($top) { $y } else { $h-1-$y }
      for ($x = $tx; $x -lt $tx+16; $x++) {
        $o = $off + (($sy*$w)+$x)*$d
        $s += 0.299*$b[$o+2] + 0.587*$b[$o+1] + 0.114*$b[$o]; $c++
      }
    }
    $v = [int]($s/$c)
    $sym = '..'
    if ($v -lt 24) { $sym = '  ' } elseif ($v -lt 48) { $sym = '--' } elseif ($v -lt 72) { $sym = '++' } elseif ($v -lt 110) { $sym = '##' } else { $sym = '@@' }
    $line += $sym
  }
  '    {0,4} {1}' -f $ty, $line
}
