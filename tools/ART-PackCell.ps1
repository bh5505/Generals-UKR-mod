# ART-PackCell.ps1 - extract one texture out of a .big and render a rect from it, so the
# claim "the installed build shows the star" can be judged by looking rather than by hashes.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [Parameter(Mandatory=$true)][string]$Entry,          # e.g. ukr_cb_small.tga
  [string]$Rect = '205,65,270,94',
  [Parameter(Mandatory=$true)][string]$Out,
  [int]$Scale = 8
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
function BE32([byte[]]$b, [int]$o) { return ([int]$b[$o]*16777216 + [int]$b[$o+1]*65536 + [int]$b[$o+2]*256 + [int]$b[$o+3]) }

$all = [IO.File]::ReadAllBytes($Big)
if ([Text.Encoding]::ASCII.GetString($all,0,4) -ne 'BIGF') { throw "not BIGF" }
$num = BE32 $all 8
$p = 16; $found = $null
for ($i=0; $i -lt $num; $i++) {
  $off = BE32 $all $p; $sz = BE32 $all ($p+4); $p += 8
  $e = [Array]::IndexOf($all, [byte]0, $p)
  if ($e -lt 0) { break }
  $name = [Text.Encoding]::ASCII.GetString($all, $p, $e-$p)
  $p = $e + 1
  if ($name -like "*$Entry") { $found = [PSCustomObject]@{ Name=$name; Off=$off; Size=$sz }; break }
}
if (-not $found) { throw "entry not found: $Entry" }
Write-Output ("found {0}  off={1:N0} size={2:N0}" -f $found.Name,$found.Off,$found.Size)

$img = New-Object 'byte[]' ([int]$found.Size)
[Array]::Copy($all, [int]$found.Off, $img, 0, [int]$found.Size)
$W = ([int]$img[12] -bor ([int]$img[13] -shl 8)); $H = ([int]$img[14] -bor ([int]$img[15] -shl 8))
$desc = [int]$img[17]; $off2 = 18 + [int]$img[0]; $top = [bool]($desc -band 0x20)
Write-Output ("  {0}x{1} bpp={2} desc=0x{3:X2}" -f $W,$H,[int]$img[16],$desc)

$r = $Rect -split ','; $x0=[int]$r[0];$y0=[int]$r[1];$x1=[int]$r[2];$y1=[int]$r[3]
$cw=$x1-$x0+1; $ch=$y1-$y0+1
$bmp = New-Object System.Drawing.Bitmap ($cw*$Scale), ($ch*$Scale)
for ($y=0; $y -lt $ch; $y++) {
  $iy = $y0+$y
  $row = if ($top) { $iy } else { $H-1-$iy }
  for ($x=0; $x -lt $cw; $x++) {
    $o = $off2 + ($row*$W + ($x0+$x))*4
    $col = [System.Drawing.Color]::FromArgb(255,[int]$img[$o+2],[int]$img[$o+1],[int]$img[$o])
    for ($zy=0;$zy -lt $Scale;$zy++){ for($zx=0;$zx -lt $Scale;$zx++){
      $bmp.SetPixel($x*$Scale+$zx, $y*$Scale+$zy, $col) } }
  }
}
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
Write-Output ("  wrote {0}  ({1}x{2})" -f $Out, ($cw*$Scale), ($ch*$Scale))
