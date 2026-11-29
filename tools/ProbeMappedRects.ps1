# ProbeMappedRects.ps1 - does every MappedImage rect actually contain drawn pixels?
#
# WHY: "the button boxes are there but blank, and still clickable" is consistent with two very
# different faults that look identical in game:
#   (a) alpha = 0 on the texture        -> ruled out for our sheets (ProbeAlpha)
#   (b) the MappedImage rect points at an EMPTY part of a valid texture
# (b) is easy to create and invisible: a 60x48 rect in the corner of a 512x512 sheet that was never
# painted. `CheckMappedImageRects` only proved the rect is INSIDE the texture. This proves the rect
# contains something.
#
# FIXED (A-16, 2 bugs that made this gate PASS while drawing black):
#   1. RECURSION. It used Get-ChildItem without -Recurse, so after the definitions moved to
#      MappedImages\HandCreated\ it walked zero files and reported "0 rects checked ... PASS".
#      A gate that inspects nothing must never pass.
#   2. THE INK TEST. It counted a pixel as "coloured" when R+G+B > 24. Our unpainted sheet
#      background is (11,11,11) = 33, i.e. every flat-black pixel counted as ink. It now uses
#      Rec.601 luma with a real threshold, and also reports peak luma so a uniformly dark rect
#      is distinguishable from an illustrated one.
param(
  [string]$MapDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [int]$MinLuma   = 60,   # a pixel this bright or brighter counts as ink
  [int]$MinInkPct = 3,    # a rect needs at least this % of ink pixels
  [int]$MinPeak   = 70    # and at least one pixel this bright (else it reads as black)
)
$ErrorActionPreference = 'Stop'

function LoadTga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $idLen = $b[0]; $type = $b[2]; $bpp = $b[16]; $desc = $b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($bpp -ne 32 -or $type -ne 2) { return $null }
  return @{ W = $w; H = $h; Data = $b; Start = (18 + $idLen); TopDown = (($desc -band 0x20) -ne 0) }
}

$cache = @{}
$fails = New-Object System.Collections.Generic.List[string]
$checked = 0; $skippedNoTex = 0

$files = @(Get-ChildItem $MapDir -Recurse -Include '*.ini','*.INI' -ErrorAction SilentlyContinue)
if ($files.Count -eq 0) {
  '=== ProbeMappedRects summary ==='
  "ERROR: no MappedImage INI files found under $MapDir"
  'RESULT: FAIL (nothing to check - a gate must not pass on an empty input set)'
  exit 1
}

foreach ($f in ($files | Sort-Object FullName -Unique)) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $tex = ''; $coords = ''; $ln = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $tex = ''; $coords = ''; $ln = $i + 1; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)') { $tex = $matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$') { $coords = $matches[1].Trim() }
    if ($s -match '^\s*End\s*$') {
      if (-not $tex -or -not $coords) { $cur = $null; continue }
      $p = Join-Path $TexDir $tex
      if (-not (Test-Path $p)) {
        # base-game textures live inside the game .big archives, not on disk; not our defect
        $skippedNoTex++
        $cur = $null; continue
      }
      if (-not $cache.ContainsKey($p)) { $cache[$p] = LoadTga $p }
      $img = $cache[$p]
      if (-not $img) { $cur = $null; continue }
      $nums = @([regex]::Matches($coords, '-?\d+') | ForEach-Object { [int]$_.Value })
      if ($nums.Count -lt 4) { $cur = $null; continue }
      $l = $nums[0]; $t = $nums[1]; $r = $nums[2]; $b2 = $nums[3]
      if ($r -le $l -or $b2 -le $t) { $cur = $null; continue }
      $checked++
      $ink = 0; $peak = 0; $n = 0
      for ($y = $t; $y -lt $b2; $y++) {
        for ($x = $l; $x -lt $r; $x++) {
          if ($x -lt 0 -or $y -lt 0 -or $x -ge $img.W -or $y -ge $img.H) { continue }
          $row = if ($img.TopDown) { $y } else { $img.H - 1 - $y }
          $o = $img.Start + ($row * $img.W + $x) * 4
          if ($o + 3 -ge $img.Data.Length) { continue }
          $n++
          $rr = $img.Data[$o + 2]; $gg = $img.Data[$o + 1]; $bb = $img.Data[$o]
          $a  = $img.Data[$o + 3]
          $lum = [int](((0.299 * $rr) + (0.587 * $gg) + (0.114 * $bb)) * $a / 255.0)
          if ($lum -gt $peak) { $peak = $lum }
          if ($lum -ge $MinLuma) { $ink++ }
        }
      }
      if ($n -eq 0) { $cur = $null; continue }
      $pct = [int]($ink * 100 / $n)
      if ($pct -lt $MinInkPct -or $peak -lt $MinPeak) {
        $fails.Add(('{0}:{1}  {2,-30} rect {3}  ink={4}% peak={5}  ({6})' -f `
          $f.Name, $ln, $cur, $coords, $pct, $peak, $tex))
      }
      $cur = $null
    }
  }
}

''
'=== ProbeMappedRects summary ==='
"rects checked            : $checked"
"rects skipped (base .big): $skippedNoTex"
"rects with no ink        : $($fails.Count)"
if ($checked -eq 0) {
  'RESULT: FAIL - zero rects were actually measured'
  exit 1
}
if ($fails.Count -eq 0) { 'RESULT: PASS - every rect contains drawn pixels' }
else { $fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }; ''; 'RESULT: FAIL'; exit 1 }
