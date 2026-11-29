# ART-StarMap.ps1 - numeric map of a TGA for star-device forensics.
# Prints a coarse colour-class grid + gold-component census. Never renders to screen.
param(
  [Parameter(Mandatory=$true)][string]$File,
  [int]$CellsX = 64,
  [int]$CellsY = 0
)
$ErrorActionPreference = 'Stop'
$b = [System.IO.File]::ReadAllBytes($File)
$W = ([int]$b[12] -bor ([int]$b[13] -shl 8))
$H = ([int]$b[14] -bor ([int]$b[15] -shl 8))
$bpp = [int]$b[16]; $desc = [int]$b[17]; $off = 18 + [int]$b[0]
$originTop = [bool]($desc -band 0x20)
Write-Output ("FILE {0}" -f (Split-Path $File -Leaf))
Write-Output ("  {0}x{1} bpp={2} desc=0x{3:X2} originTop={4} bytes={5}" -f $W,$H,$bpp,$desc,$originTop,$b.Length)

function Px([int]$x,[int]$y) {
  $row = if ($originTop) { $y } else { $H - 1 - $y }
  $o = $off + ($row * $W + $x) * 4
  return @{ B=[int]$b[$o]; G=[int]$b[$o+1]; R=[int]$b[$o+2]; A=[int]$b[$o+3] }
}
# class: . transparent  B blue  Y gold/yellow  W white  K dark  g grey/green  o other
function ClassOf($p) {
  if ($p.A -lt 24) { return '.' }
  $r=$p.R; $g=$p.G; $bl=$p.B
  $mx=[Math]::Max($r,[Math]::Max($g,$bl)); $mn=[Math]::Min($r,[Math]::Min($g,$bl))
  $sat = if ($mx -gt 0) { ($mx-$mn)/[double]$mx } else { 0 }
  if ($sat -lt 0.14) {
    if ($mx -ge 205) { return 'W' }
    if ($mx -le 70)  { return 'K' }
    return 'g'
  }
  if (($bl - $r) -gt 25 -and $bl -gt 60) { return 'B' }
  if (($r - $bl) -gt 40 -and $g -gt 90) {
    if ($r -ge 205 -and $g -ge 190 -and $bl -lt 120) { return 'Y' }
    return 'Y'
  }
  if ($g -gt $r -and $g -gt $bl) { return 'g' }
  return 'o'
}

if ($CellsY -le 0) { $CellsY = [int][Math]::Round($CellsX * $H / [double]$W / 2.0); if ($CellsY -lt 1) { $CellsY = 1 } }
$cw = $W / [double]$CellsX; $chh = $H / [double]$CellsY
Write-Output ("  grid {0}x{1} (cell {2:N1}x{3:N1}px)  . transp B blue Y gold W white K dark g grey o other" -f $CellsX,$CellsY,$cw,$chh)
$hdr = '     '
for ($cx=0; $cx -lt $CellsX; $cx++) { if ($cx % 10 -eq 0) { $hdr += [string]([int]($cx/10)) } else { $hdr += ' ' } }
Write-Output ($hdr + '  (col tens)')
for ($cy=0; $cy -lt $CellsY; $cy++) {
  $y0=[int][Math]::Floor($cy*$chh); $y1=[int][Math]::Floor(($cy+1)*$chh); if ($y1 -le $y0) { $y1=$y0+1 }
  $line = ''
  for ($cx=0; $cx -lt $CellsX; $cx++) {
    $x0=[int][Math]::Floor($cx*$cw); $x1=[int][Math]::Floor(($cx+1)*$cw); if ($x1 -le $x0) { $x1=$x0+1 }
    $cnt=@{}
    for ($yy=$y0; $yy -lt $y1 -and $yy -lt $H; $yy += 1) { for ($xx=$x0; $xx -lt $x1 -and $xx -lt $W; $xx += 1) {
      $c = ClassOf (Px $xx $yy); if ($cnt.ContainsKey($c)) { $cnt[$c]++ } else { $cnt[$c]=1 } } }
    $best='?'; $bn=-1
    foreach ($k in $cnt.Keys) { if ($cnt[$k] -gt $bn) { $bn=$cnt[$k]; $best=$k } }
    $line += $best
  }
  Write-Output ("{0,4}: {1}" -f $y0, $line)
}
# palette census
$pal=@{}; $n=0
for ($y=0;$y -lt $H;$y++) { for ($x=0;$x -lt $W;$x++) { $c=ClassOf (Px $x $y); if ($pal.ContainsKey($c)) { $pal[$c]++ } else { $pal[$c]=1 }; $n++ } }
$parts = foreach ($k in ($pal.Keys | Sort-Object)) { "{0}={1} ({2:P1})" -f $k,$pal[$k],($pal[$k]/[double]$n) }
Write-Output ("  palette: " + ($parts -join '  '))

