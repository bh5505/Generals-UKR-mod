# ProbePortraitEmblem.ps1 - what colour is the faction mark actually drawn in, and is it on-subject?
#
# WHY: the contact sheet shows the building mark reading green/teal on several cells, not the
# faction yellow it is drawn with. Either a channel is being corrupted downstream of the mark, or
# my eye is wrong at thumbnail size. This decides it with numbers: for each building cell it finds
# the most saturated pixels and reports their hue and RGB. No guessing.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [int]$CellW = 120, [int]$CellH = 96, [int]$PitchX = 124, [int]$PitchY = 100,
  [int[]]$Cells = @(11, 12, 13, 14, 15, 17, 20, 21)
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')
$s = ReadTga $Sheet

foreach ($idx in $Cells) {
  $col = $idx % 8
  $row = [int][Math]::Floor($idx / 8)
  $ox = 1 + $col * $PitchX
  $oy = 1 + $row * $PitchY
  # brightest saturated cluster = the mark
  $best = $null; $bestScore = -1
  for ($y = 2; $y -lt $CellH - 6; $y++) {
    for ($x = 2; $x -lt $CellW - 2; $x++) {
      $c = $s.Px[($oy + $y) * $s.W + ($ox + $x)]
      $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
      $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
      if ($mx -eq 0) { continue }
      $sat = ($mx - $mn) / [double]$mx
      $score = $sat * ($mx / 255.0)
      if ($score -gt $bestScore) { $bestScore = $score; $best = @($r, $g, $b, $x, $y, $sat) }
    }
  }
  if (-not $best) { "cell #$idx : no saturated pixel"; continue }
  $r = $best[0]; $g = $best[1]; $b = $best[2]
  # hue in degrees
  $rf = $r / 255.0; $gf = $g / 255.0; $bf = $b / 255.0
  $mx = [Math]::Max($rf, [Math]::Max($gf, $bf)); $mn = [Math]::Min($rf, [Math]::Min($gf, $bf))
  $d = $mx - $mn
  $hue = 0.0
  if ($d -gt 0.0001) {
    if ($mx -eq $rf) { $hue = 60 * ((($gf - $bf) / $d) % 6) }
    elseif ($mx -eq $gf) { $hue = 60 * (($bf - $rf) / $d + 2) }
    else { $hue = 60 * (($rf - $gf) / $d + 4) }
  }
  if ($hue -lt 0) { $hue += 360 }
  "cell #$idx at ($($best[3]),$($best[4])) : RGB=($r,$g,$b) hue=$([Math]::Round($hue))deg sat=$([Math]::Round($best[5],2))"
}
''
'faction yellow #FFD700 is hue 50deg. hue 60-180 would be a green/corrupted channel.'
