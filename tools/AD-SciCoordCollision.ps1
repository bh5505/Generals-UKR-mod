# AD-SciCoordCollision.ps1 - find MappedImage blocks that point at the SAME rect on the same sheet.
#
# WHY: AD-ScienceCells.ps1 found nine science cells with identical measurements (195 colours,
# edge/px 6.20, ink 0.418). Identical measurements to three decimals means identical pixels, which
# for a shared sheet means identical Coords. "Empty" and "collided" are different defects with
# different fixes; this distinguishes them by reading the declarations, not the art.
#
# ASCII only. Read-only.
param(
  [string]$Ini = '',
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $Ini) { $Ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI' }

$lines = [System.IO.File]::ReadAllLines($Ini, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = [pscustomobject]@{ Name = $matches[1]; Tex = ''; L = -1; T = 0; R = 0; B = 0; Line = $i + 1 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L = [int]$matches[1]; $cur.T = [int]$matches[2]; $cur.R = [int]$matches[3]; $cur.B = [int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { if ($cur.L -ge 0) { $imgs += $cur }; $cur = $null }
  }
}

function Get-Collisions($set) {
  return @($set | Group-Object { '{0}|{1},{2},{3},{4}' -f $_.Tex, $_.L, $_.T, $_.R, $_.B } | Where-Object { $_.Count -gt 1 })
}

if ($SelfTest) {
  '=== SELF-TEST: the collision rule must FIRE on a shared rect and stay quiet otherwise ==='
  $bad = @(
    [pscustomobject]@{ Name = 'A'; Tex = 's.tga'; L = 1; T = 1; R = 61; B = 49 }
    [pscustomobject]@{ Name = 'B'; Tex = 's.tga'; L = 1; T = 1; R = 61; B = 49 }
    [pscustomobject]@{ Name = 'C'; Tex = 's.tga'; L = 63; T = 1; R = 123; B = 49 }
  )
  $good = @(
    [pscustomobject]@{ Name = 'A'; Tex = 's.tga'; L = 1; T = 1; R = 61; B = 49 }
    [pscustomobject]@{ Name = 'C'; Tex = 's.tga'; L = 63; T = 1; R = 123; B = 49 }
    [pscustomobject]@{ Name = 'D'; Tex = 'other.tga'; L = 1; T = 1; R = 61; B = 49 }
  )
  $cb = @(Get-Collisions $bad)
  $cg = @(Get-Collisions $good)
  '  shared rect      : groups={0}  -> fires : {1}' -f $cb.Count, ($cb.Count -gt 0)
  '  distinct rects   : groups={0}  -> fires : {1}' -f $cg.Count, ($cg.Count -gt 0)
  '  same rect but different sheet must NOT fire: {0}' -f ($cg.Count -eq 0)
  $ok = (($cb.Count -eq 1) -and ($cg.Count -eq 0))
  'RESULT: ' + $(if ($ok) { 'PASS' } else { 'FAIL' })
  exit $(if ($ok) { 0 } else { 1 })
}

"blocks with coords: {0}" -f $imgs.Count
$cols = Get-Collisions $imgs
''
'=== MappedImage blocks sharing one rect on the same sheet ==='
if ($cols.Count -eq 0) { '  none' }
foreach ($g in ($cols | Sort-Object { -$_.Count })) {
  $first = $g.Group[0]
  '  {0}x  {1}  Coords L{2} T{3} R{4} B{5}  (first at line {6})' -f $g.Count, $first.Tex, $first.L, $first.T, $first.R, $first.B, $first.Line
  foreach ($m in $g.Group) { '        - {0}  (line {1})' -f $m.Name, $m.Line }
}
''
'=== cells whose rect lies outside its declared sheet ==='
$sheetSizes = @{}
foreach ($n in ($imgs | Select-Object -ExpandProperty Tex -Unique)) {
  $p = Join-Path $root ('mod\uk\Art\Textures\' + $n)
  if (Test-Path $p) {
    $bt = [System.IO.File]::ReadAllBytes($p)
    $sheetSizes[$n] = @(([int]$bt[12] -bor ([int]$bt[13] -shl 8)), ([int]$bt[14] -bor ([int]$bt[15] -shl 8)))
  }
}
$oob = @()
foreach ($m in $imgs) {
  if (-not $sheetSizes.ContainsKey($m.Tex)) { $oob += "$($m.Name): sheet $($m.Tex) MISSING"; continue }
  $sz = $sheetSizes[$m.Tex]
  if ($m.R -gt $sz[0] -or $m.B -gt $sz[1] -or $m.L -lt 0 -or $m.T -lt 0) {
    $oob += ('{0}: rect {1},{2}-{3},{4} outside {5}x{6}' -f $m.Name, $m.L, $m.T, $m.R, $m.B, $sz[0], $sz[1])
  }
}
if ($oob.Count -eq 0) { '  none - every declared rect is inside its sheet' } else { $oob | ForEach-Object { '  ' + $_ } }
''
'colliding groups: {0}   rects out of bounds: {1}' -f $cols.Count, $oob.Count
