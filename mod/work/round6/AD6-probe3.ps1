# AD6-probe3.ps1 - inspect the *_48.tga files and check refs
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
function ReadTgaTopDown([string]$p) {
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $bmp = New-Object System.Drawing.Bitmap($w, $h)
  for ($y = 0; $y -lt $h; $y++) {
    $row = $h - 1 - $y
    $off = 18 + ($row * $w * 4)
    for ($x = 0; $x -lt $w; $x++) {
      $i = $off + ($x * 4)
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, [int]$b[$i + 2], [int]$b[$i + 1], [int]$b[$i]))
    }
  }
  return $bmp
}
$root = 'C:\Users\libby\Default Project'
foreach ($n in 'ZelenskyPortrait_48','HromPortrait_48','MelnykPortrait_48') {
  $p = Join-Path $root ("mod\uk\Art\Textures\$n.tga")
  $b = [System.IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h = [int]$b[14] -bor ([int]$b[15] -shl 8)
  "$n.tga  ${w}x${h} bpp=$([int]$b[16]) desc=0x$('{0:X2}' -f $b[17]) bytes=$($b.Length)"
}
""
"--- references in INI ---"
Push-Location $root
$hits = Select-String -Path "mod\uk\Data\INI\MappedImages\HandCreated\*.INI","mod\uk\Data\INI\Object\Ukr-*.ini" -Pattern "Portrait_48" -SimpleMatch -ErrorAction SilentlyContinue
if ($hits) { $hits | ForEach-Object { "$($_.Filename):$($_.LineNumber): $($_.Line.Trim())" } } else { "no references to *_48.tga" }
Pop-Location
