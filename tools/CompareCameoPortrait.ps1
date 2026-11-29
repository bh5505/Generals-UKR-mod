# CompareCameoPortrait.ps1 - put a shipped cameo beside its new portrait, both at 3x, one PNG.
# The "same identity" question is finally a visual one; this is the smallest oracle that answers it.
param(
  [string]$Object = 'Ukr_Bober',
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\ui\preview\_cmp.png'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$port = ReadTga 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga'
$cam  = ReadTga 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_cameos.tga'

# portrait rect from the fragment
$frag = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini'
$lines = [System.IO.File]::ReadAllLines($frag)
$pL = 0; $pT = 0; $pending = $null; $co = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*;\s*(\S+)\s+<-\s+was\s+') { $pending = $matches[1] }
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)' -and $pending -eq $Object) { $co = $null
    for ($j = $i; $j -lt $i + 8; $j++) { if ($lines[$j] -match 'Coords\s*=\s*(.+)') { $co = $matches[1]; break } }
    $n = @([regex]::Matches($co, '-?\d+') | ForEach-Object { [int]$_.Value }); $pL = $n[0]; $pT = $n[1]; break }
}
# cameo rect: the button that builds this object
$cL = 0; $cT = 0
foreach ($f in (Get-ChildItem 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton' -Filter *.ini)) {
  $cur = $null; $bi = $null; $ob = $null
  foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
    $s = $line -replace '\s*;.*$', ''
    if ($s -match '^\s*CommandButton\s+(\S+)') { if ($cur -and $ob -eq $Object) { $want = $bi }; $cur = $matches[1]; $bi = $null; $ob = $null; continue }
    if ($s -match '^\s*ButtonImage\s*=\s*(\S+)') { $bi = $matches[1] }
    if ($s -match '^\s*Object\s*=\s*(\S+)') { $ob = $matches[1] }
  }
  if ($ob -eq $Object) { $want = $bi }
}
$ml = [System.IO.File]::ReadAllLines('C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI')
for ($i = 0; $i -lt $ml.Count; $i++) {
  if ($ml[$i] -match "^\s*MappedImage\s+$([regex]::Escape($want))\s*$") {
    for ($j = $i; $j -lt $i + 8; $j++) { if ($ml[$j] -match 'Coords\s*=\s*(.+)') { $n = @([regex]::Matches($matches[1], '-?\d+') | ForEach-Object { [int]$_.Value }); $cL = $n[0]; $cT = $n[1]; break } }
    break
  }
}
"object $Object  cameo=$want at ($cL,$cT)  portrait at ($pL,$pT)"

$z = 3
$cw = 60 * $z; $ch = 48 * $z
$pw = 120 * $z; $ph = 96 * $z
$gap = 10
$bw = $cw + $gap + $pw + $gap * 2
$bh = [Math]::Max($ch, $ph) + $gap * 2
$bmp = New-Object System.Drawing.Bitmap -ArgumentList @([int]$bw, [int]$bh)
for ($y = 0; $y -lt $bh; $y++) { for ($x = 0; $x -lt $bw; $x++) { $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, 28, 28, 32)) } }
for ($y = 0; $y -lt $ch; $y++) {
  for ($x = 0; $x -lt $cw; $x++) {
    $c = $cam.Px[($cT + [int]($y / $z)) * $cam.W + ($cL + [int]($x / $z))]
    $bmp.SetPixel($gap + $x, $gap + $y, [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
  }
}
for ($y = 0; $y -lt $ph; $y++) {
  for ($x = 0; $x -lt $pw; $x++) {
    $c = $port.Px[($pT + [int]($y / $z)) * $port.W + ($pL + [int]($x / $z))]
    $bmp.SetPixel($gap + $cw + $gap + $x, $gap + $y, [System.Drawing.Color]::FromArgb((($c -shr 24) -band 0xFF), (($c -shr 16) -band 0xFF), (($c -shr 8) -band 0xFF), ($c -band 0xFF)))
  }
}
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out"
