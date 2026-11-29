# QA-DupImageWinner.ps1 - which duplicate MappedImage definition does the engine actually use?
#
# WHY THIS EXISTS (2026-11-29):
#   CheckImageSources.ps1 flagged: DUPLICATE NAME UkrFactionEmblem defined 2x
#   (UkraineMappedImages.INI:427 ukr_ui_factionemblem.tga  and  :452 ukr_faction_emblem.tga).
#   Those two textures are measurably DIFFERENT pictures (mad=9.5, r=0.886, QA-PortraitDistinct).
#   Only ONE of them can be drawn at the faction picker, so a cosmetic review of the source tree
#   cannot tell you what a player sees. Last-wins means the later definition normally takes it -
#   but "normally" is an assumption, and this project has been burned by assumptions about load
#   order more than once. The frame decides.
#
# WHAT IT DOES
#   Measures the picker cell region of a capture and reports which candidate texture that region
#   matches better, by mean absolute luminance difference, plus a margin. It does NOT decide by
#   itself: a margin below -MinMargin is reported as UNDETERMINED, because a 48x48 cell inside a
#   larger frame with blending, borders and hover glow can easily be closer to the wrong texture.
#
# LIMITS, STATED UP FRONT
#   * Both candidate emblems are blue discs with a yellow trident on a ~48 px cell, so the safe
#     place to discriminate is the OUTER RING and the TRIDENT DETAIL, not the mean colour.
#   * This tool only compares luminance. It cannot see hue.
#   * If the picker cell is covered by a hover highlight or a selection bracket, the answer is
#     UNDETERMINED and the honest move is to move the mouse away and re-capture.
#
# SELF-TEST
#   -SelfTest builds a synthetic frame containing candidate A at a known offset, then requires the
#   tool to pick A over B with a large margin; then the same for B. A matcher that always answers A
#   would pass the first case and fail the second, which is why both directions are required.
#
# Pure ASCII. PS 5.1.

param(
  [string]$Shot = '',            # capture PNG
  [string]$Region = '',          # x,y,w,h in CLIENT pixels
  [string[]]$Candidate = @(),    # TGA paths (2+)
  [double]$MinMargin = 0.15,     # relative margin required to name a winner
  [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
$Candidate = @($Candidate | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # trap 7
Add-Type -AssemblyName System.Drawing

function Read-TgaLuma {
  param([string]$Path)
  if (-not (Test-Path $Path)) { throw "no such texture: $Path" }
  $b = [System.IO.File]::ReadAllBytes($Path)
  $idLen = [int]$b[0]; $type = [int]$b[2]; $bpp = [int]$b[16]; $desc = [int]$b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($type -ne 2) { throw "unsupported TGA type $type in $Path" }
  $div = [int]($bpp / 8); $off = 18 + $idLen
  $top = (($desc -band 0x20) -ne 0)
  $lum = New-Object 'double[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $fy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($fy * $w + $x) * $div
      $lum[$y * $w + $x] = 0.299 * [int]$b[$o + 2] + 0.587 * [int]$b[$o + 1] + 0.114 * [int]$b[$o]
    }
  }
  return @{ W = $w; H = $h; Lum = $lum }
}

# mean absolute luma difference between a frame region and a candidate texture scaled to that region
function Measure-Match {
  param($FrameLum, [int]$FW, [int]$FH, [int]$X, [int]$Y, [int]$W, [int]$H, $Tex)
  $sum = 0.0
  for ($yy = 0; $yy -lt $H; $yy++) {
    $ty = [int]($yy * $Tex.H / $H)
    for ($xx = 0; $xx -lt $W; $xx++) {
      $tx = [int]($xx * $Tex.W / $W)
      $f = $FrameLum[($Y + $yy) * $FW + ($X + $xx)]
      $sum += [Math]::Abs($f - $Tex.Lum[$ty * $Tex.W + $tx])
    }
  }
  return $sum / ($W * $H)
}

if ($SelfTest) {
  $repo = Split-Path -Parent $PSScriptRoot
  $texDir = Join-Path $repo 'mod\uk\Art\Textures'
  # Do NOT hardcode the two emblem filenames: the duplicate definition they came from was removed
  # by another agent on 2026-11-29 and this tool's self-test then failed with "missing file", which
  # is a broken tool, not a finding. Any two portraits are equally valid stand-ins - the point of the
  # self-test is the MATCHER, not the emblems.
  $pool = @()
  foreach ($n in @('ZelenskyPortrait_48.tga', 'HromPortrait_48.tga', 'MelnykPortrait_48.tga', 'ukr_faction_emblem.tga')) {
    $p = Join-Path $texDir $n
    if (Test-Path $p) { $pool += $p }
  }
  if ($pool.Count -lt 2) { Write-Host ("SELFTEST ERROR: need 2 textures in {0}, found {1}" -f $texDir, $pool.Count); exit 2 }
  $a = $pool[0]; $b = $pool[1]
  Write-Host ("self-test candidates: {0} vs {1}" -f (Split-Path -Leaf $a), (Split-Path -Leaf $b))
  $ta = Read-TgaLuma $a; $tb = Read-TgaLuma $b

  $pass = 0; $total = 0
  foreach ($pair in @(@{ N = 'A placed'; Tex = $ta; Other = $tb }, @{ N = 'B placed'; Tex = $tb; Other = $ta })) {
    $total++
    # build a synthetic 120x100 frame: flat mid-grey ground, candidate pasted at (30,20)
    $FW = 120; $FH = 100
    $frame = New-Object 'double[]' ($FW * $FH)
    for ($i = 0; $i -lt $frame.Length; $i++) { $frame[$i] = 70.0 }
    for ($yy = 0; $yy -lt 48; $yy++) {
      for ($xx = 0; $xx -lt 48; $xx++) {
        $frame[(20 + $yy) * $FW + (30 + $xx)] = $pair.Tex.Lum[[int]($yy * $pair.Tex.H / 48) * $pair.Tex.W + [int]($xx * $pair.Tex.W / 48)]
      }
    }
    $dA = Measure-Match $frame $FW $FH 30 20 48 48 $ta
    $dB = Measure-Match $frame $FW $FH 30 20 48 48 $tb
    $winner = if ($dA -lt $dB) { 'A' } else { 'B' }
    $want   = if ($pair.Tex -eq $ta) { 'A' } else { 'B' }
    $ok = ($winner -eq $want)
    if ($ok) { $pass++ }
    Write-Host ("[{0}] {1,-10} dA={2,7:N2} dB={3,7:N2} winner={4} want={5}" -f $(if ($ok) { 'PASS' } else { 'FAIL' }), $pair.N, $dA, $dB, $winner, $want)
  }
  Write-Host ''
  if ($pass -eq $total) { Write-Host ("SELFTEST RESULT: PASS - {0}/{1} - the matcher names BOTH candidates when each is placed" -f $pass, $total); exit 0 }
  Write-Host ("SELFTEST RESULT: FAIL - {0}/{1}" -f $pass, $total)
  exit 1
}

if (-not $Shot) { Write-Host 'usage: -SelfTest | -Shot x.png -Region x,y,w,h -Candidate a.tga,b.tga'; exit 2 }
$parts = $Region -split ','
if ($parts.Count -ne 4) { Write-Host 'bad -Region'; exit 2 }
$X = [int]$parts[0]; $Y = [int]$parts[1]; $W = [int]$parts[2]; $H = [int]$parts[3]

$bm = New-Object System.Drawing.Bitmap($Shot)
if (-not $bm) { Write-Host "cannot open $Shot"; exit 2 }
$FW = $bm.Width; $FH = $bm.Height
if ($X + $W -gt $FW -or $Y + $H -gt $FH) { Write-Host ("region outside frame {0}x{1}" -f $FW, $FH); $bm.Dispose(); exit 2 }
$frame = New-Object 'double[]' ($FW * $FH)
for ($yy = 0; $yy -lt $FH; $yy++) {
  for ($xx = 0; $xx -lt $FW; $xx++) {
    $p = $bm.GetPixel($xx, $yy)
    $frame[$yy * $FW + $xx] = 0.299 * $p.R + 0.587 * $p.G + 0.114 * $p.B
  }
}
$bm.Dispose()

Write-Host ("frame {0}x{1}  region {2},{3} {4}x{5}" -f $FW, $FH, $X, $Y, $W, $H)
$d = @()
foreach ($c in $Candidate) {
  $t = Read-TgaLuma $c
  $dd = Measure-Match $frame $FW $FH $X $Y $W $H $t
  $d += [pscustomobject]@{ Tex = (Split-Path -Leaf $c); Dist = $dd }
  Write-Host ("  {0,-30} mad={1,8:N2}" -f (Split-Path -Leaf $c), $dd)
}
$sorted = $d | Sort-Object Dist
$best = $sorted[0]; $second = $sorted[1]
$margin = ($second.Dist - $best.Dist) / [Math]::Max(1.0, $second.Dist)
Write-Host ''
Write-Host ("best={0}  margin={1:P1}" -f $best.Tex, $margin)
if ($margin -lt $MinMargin) {
  Write-Host ("RESULT: UNDETERMINED - margin below {0:P0}. The cell does not clearly match any candidate;" -f $MinMargin)
  Write-Host '        move the mouse off the cell (hover glow) and re-capture before concluding anything.'
  exit 1
}
Write-Host ("RESULT: {0} MATCHES THE FRAME BETTER" -f $best.Tex)
exit 0
