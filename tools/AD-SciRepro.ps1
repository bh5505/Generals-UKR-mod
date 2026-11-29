# AD-SciRepro.ps1 - diagnose why 9 cells of ukr_ui_sci60.tga are blank.
#
# Hypothesis A: the drawing function for those names produces nothing (draw bug).
# Hypothesis B: the drawing works but the cell is not reached / is overwritten (pack bug).
#
# Test: re-run the canonical builder into a THROWAWAY out dir with -NoIni, then measure the
# 9 suspect cells. Never touches the ship tree.
# Pure ASCII. Read-only against the ship tree.
param(
  [string]$TmpRoot = 'C:\Users\libby\AppData\Local\Temp\opencode\ad-scirepro'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not (Test-Path $TmpRoot)) { New-Item -ItemType Directory -Force -Path $TmpRoot | Out-Null }

$suspects = @('ukr_upg_salvage','ukr_upg_ap','ukr_upg_armour','ukr_upg_cbt','ukr_upg_fibre','ukr_upg_mig','ukr_unit_recon','ukr_unit_fpv','ukr_sci_repair2')

'=== rebuilding sci60 into {0} ===' -f $TmpRoot
$build = Join-Path $root 'tools\BuildUkrSci60.ps1'
& powershell -NoProfile -ExecutionPolicy Bypass -File $build -OutDir $TmpRoot -PreviewDir (Join-Path $TmpRoot 'preview') -NoIni 2>&1 | ForEach-Object { '   ' + $_ }

$newSheet = Join-Path $TmpRoot 'ukr_ui_sci60.tga'
if (-not (Test-Path $newSheet)) { 'RESULT: the builder did not write a sheet - cannot diagnose'; exit 1 }

# compare the rebuilt sheet's same rects against the shipped sheet
function Read-Rect([string]$p, [int]$l, [int]$t, [int]$r, [int]$b) {
  $bb = [IO.File]::ReadAllBytes($p)
  $w = [int]$bb[12] + 256*[int]$bb[13]
  $h = [int]$bb[14] + 256*[int]$bb[15]
  $d = [int]($bb[16]/8)
  $top = [bool]($bb[17] -band 0x20)
  $off = 18
  if ($bb[1] -ne 0) { $off += $bb[0]*4 }
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($yy = $t; $yy -lt $b; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    for ($xx = $l; $xx -lt $r; $xx++) {
      $o = $off + (($sy*$w)+$xx)*$d
      [void]$set.Add((([int]$bb[$o+2] -shl 16) -bor ([int]$bb[$o+1] -shl 8) -bor [int]$bb[$o]))
    }
  }
  return $set.Count
}

$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$rect = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines($ini)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; l=0;t=0;r=0;b=0 }; continue }
  if ($cur) {
    if ($line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rect[$cur.n] = $cur; $cur = $null }
  }
}

$shipSheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
''
'  {0,-22} {1,10} {2,10}  verdict' -f 'cell','SHIPPED','REBUILT'
foreach ($n in $suspects) {
  if (-not $rect.ContainsKey($n)) { '  {0,-22} no rect' -f $n; continue }
  $r = $rect[$n]
  $shipped = Read-Rect $shipSheet $r.l $r.t $r.r $r.b
  $rebuilt = Read-Rect $newSheet $r.l $r.t $r.r $r.b
  $v = 'same'
  if ($rebuilt -gt $shipped * 2) { $v = 'BUILDER DRAWS ART -> shipped sheet was blanked later' }
  elseif ($shipped -gt $rebuilt * 2) { $v = 'shipped has art, rebuilt poor' }
  '  {0,-22} {1,10} {2,10}  {3}' -f $n, $shipped, $rebuilt, $v
}
''
'REBUILT sheet kept at: {0}' -f $newSheet
'Run this after any change to BuildUkrSci60.ps1 or the drawing functions.'
