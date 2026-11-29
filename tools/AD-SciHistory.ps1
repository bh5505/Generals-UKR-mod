# AD-SciHistory.ps1 - did the sci cells EVER contain art? Check every versioned copy of the sheet.
# Round 5 claimed six of these were fixed by repointing at spare art. If a version has content
# there, a later merge destroyed it. If none does, the round-5 claim was wrong.
param(
  [string]$SheetName = 'ukr_ui_sci60.tga',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
. (Join-Path $PSScriptRoot 'AD-Tga.ps1')
$root = Split-Path $PSScriptRoot -Parent

# the nine duplicated sci cells + a known-good control
$cells = @(
  @{ n = 'fpv';           c = @(311,151,371,199) },
  @{ n = 'salvage';       c = @(311,101,371,149) },
  @{ n = 'fibre';         c = @(63,151,123,199) },
  @{ n = 'ammo';          c = @(373,101,433,149) },
  @{ n = 'armour';        c = @(435,101,495,149) },
  @{ n = 'counterbattery';c = @(1,151,61,199) },
  @{ n = 'repair2';       c = @(435,51,495,99) },
  @{ n = 'mig';           c = @(125,151,185,199) },
  @{ n = 'recon_unit';    c = @(249,151,309,199) },
  @{ n = 'recon_CONTROL'; c = @(1,1,61,49) }
)

function CellColours($bmp, $c) {
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = $c[1]; $y -lt $c[3]; $y++) {
    for ($x = $c[0]; $x -lt $c[2]; $x++) {
      $p = $bmp.GetPixel($x, $y)
      [void]$set.Add(($p.R -shl 16) -bor ($p.G -shl 8) -bor $p.B)
    }
  }
  return $set.Count
}

$files = New-Object 'System.Collections.Generic.List[string]'
$files.Add((Join-Path $root ('mod\uk\Art\Textures\' + $SheetName)))
foreach ($d in @('v2.19-art-complete', 'v2.20-art-merge', 'v2.20a-pre-docs', 'v2.20b-lan-docs', 'v2.21-round6-baseline', 'v2.18-grok-final-art', 'v2.17-grok-art', 'v2.16-science-icons')) {
  $p = Join-Path $root ('mod\versions\' + $d + '\Art\Textures\' + $SheetName)
  if (Test-Path $p) { $files.Add($p) }
}

'{0,-58} {1}' -f 'file', (($cells | ForEach-Object { $_.n.Substring(0, [Math]::Min(9, $_.n.Length)) }) -join ' ')
$blankCounts = @{}
foreach ($f in $files) {
  $bmp = Read-Tga $f
  $line = ''
  foreach ($cl in $cells) { $line += ('{0,9} ' -f (CellColours $bmp $cl.c)) }
  $rel = $f.Replace($root + '\', '')
  '{0,-58} {1}' -f $rel, $line
  $bmp.Dispose()
}
''
'BLANK threshold: a cell showing only the sheet backdrop measures ~180-200 colours (noise).'
'A drawn cell measures 600+. Anything in the 180-220 range is still empty.'
