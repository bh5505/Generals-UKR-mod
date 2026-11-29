# AD-CellFiles.ps1 - are the 35 rendered cell60 files real art or blank? (colour count + luma range)
param([string]$Dir = 'mod\work\ui\render\cells60')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent
$full = Join-Path $root $Dir

'{0,-32} {1,8} {2,8} {3,8} {4}' -f 'cell', 'colours', 'lumMin', 'lumMax', 'verdict'
$blank = 0; $art = 0
foreach ($f in (Get-ChildItem $full -Filter *.tga | Sort-Object Name)) {
  $bmp = Read-Tga $f.FullName
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  $mn = 255.0; $mx = 0.0
  for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
      $p = $bmp.GetPixel($x, $y)
      [void]$set.Add(($p.R -shl 16) -bor ($p.G -shl 8) -bor $p.B)
      $l = 0.2126 * $p.R + 0.7152 * $p.G + 0.0722 * $p.B
      if ($l -lt $mn) { $mn = $l }
      if ($l -gt $mx) { $mx = $l }
    }
  }
  $v = if ($set.Count -lt 40 -and ($mx - $mn) -lt 30) { 'BLANK'; $script:blank++ } else { 'art'; $script:art++ }
  '{0,-32} {1,8} {2,8:N1} {3,8:N1}  {4}' -f $f.Name, $set.Count, $mn, $mx, $v
  $bmp.Dispose()
}
''
"blank: $blank   art: $art"
