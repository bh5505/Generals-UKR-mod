# AD8-OffsetMap.ps1 - prove (or refute) that the drawn cells are displaced from the INI rects.
#
# The shipped ukr_ui_sci60.tga has 30 drawn cells, all at Top >= 301. The INI addresses cells at
# Top 1..199. That is suspicious: a constant offset would mean the art EXISTS but the sheet is
# mid-migration, in which case drawing new icons would be the wrong repair and would overwrite good
# art. A non-constant offset would mean something worse.
#
# This reads the INI MappedImage rects for ukr_ui_sci60, scans the sheet for drawn cells, and reports
# the offset histogram. A single dominant offset = displacement. Many offsets = corruption.
param([string]$Sheet = 'mod\uk\Art\Textures\ukr_ui_sci60.tga',
      [string]$Ini = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
      [int]$PitchX = 62, [int]$PitchY = 50, [int]$CW = 60, [int]$CH = 48)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = Split-Path $PSScriptRoot -Parent
$sp = Join-Path $root $Sheet; $ip = Join-Path $root $Ini

# ---- INI rects
$rects = @()
$cur = $null
foreach ($line in (Get-Content $ip)) {
  if ($line -match '^\s*MappedImage\s+(\S+)\s*$') { $cur = $Matches[1]; $rects += @{ Name = $cur; Tex = ''; C = $null } }
  if ($cur -and $line -match '^\s*Texture\s*=\s*(\S+)') { $rects[-1].Tex = $Matches[1] }
  if ($cur -and $line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
    $rects[-1].C = [int]$Matches[1], [int]$Matches[2], [int]$Matches[3], [int]$Matches[4]
    $cur = $null
  }
}
$mine = @($rects | Where-Object { $_.Tex -eq 'ukr_ui_sci60.tga' -and $_.C -ne $null })
'the sheet INI declares {0} MappedImages' -f $mine.Count

# ---- drawn cells
$b = [System.IO.File]::ReadAllBytes($sp)
$W = [int]$b[12] -bor ([int]$b[13] -shl 8); $H = [int]$b[14] -bor ([int]$b[15] -shl 8)
$bmp = New-Object System.Drawing.Bitmap($W, $H)
for ($y = 0; $y -lt $H; $y++) { $row = $H - 1 - $y; $off = 18 + ($row * $W * 4)
  for ($x = 0; $x -lt $W; $x++) { $j = $off + ($x * 4); $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb([int]$b[$j+3],[int]$b[$j+2],[int]$b[$j+1],[int]$b[$j])) } }

function IsDrawn([int]$x0, [int]$y0) {
  $x1 = $x0 + $CW; $y1 = $y0 + $CH
  if ($x1 -gt $W -or $y1 -gt $H) { return $false }
  $colors = @{}; $es = 0.0; $en = 0
  for ($y = $y0; $y -lt $y1; $y++) {
    for ($x = $x0; $x -lt $x1; $x++) {
      $cc = $bmp.GetPixel($x, $y); $k = "$($cc.R),$($cc.G),$($cc.B)"
      if ($colors.ContainsKey($k)) { $colors[$k]++ } else { $colors[$k] = 1 }
      if ($x -lt ($x1-1) -and $y -lt ($y1-1)) {
        $l0 = 0.2126*$cc.R+0.7152*$cc.G+0.0722*$cc.B
        $c2 = $bmp.GetPixel($x+1,$y); $c3 = $bmp.GetPixel($x,$y+1)
        $l1 = 0.2126*$c2.R+0.7152*$c2.G+0.0722*$c2.B
        $l2 = 0.2126*$c3.R+0.7152*$c3.G+0.0722*$c3.B
        $es += [Math]::Abs($l1-$l0)+[Math]::Abs($l2-$l0); $en++
      }
    }
  }
  $edge = if ($en -gt 0) { $es/$en } else { 0 }
  return (($colors.Count -gt 6) -and ($edge -gt 4.0))
}

$drawn = @()
for ($r = 0; $r -lt [int](($H-1)/$PitchY); $r++) {
  for ($c = 0; $c -lt [int](($W-1)/$PitchX); $c++) {
    $x0 = $c*$PitchX+1; $y0 = $r*$PitchY+1
    if (IsDrawn $x0 $y0) { $drawn += @{ X = $x0; Y = $y0 } }
  }
}
'drawn cells on sheet: {0}' -f $drawn.Count
''
'--- does each INI rect land on a drawn cell? ---'
'{0,-28} {1,-22} {2,10} {3,10}' -f 'MappedImage', 'INI rect', 'drawn@INI', 'drawn@+300y'
$hit = 0; $hitShift = 0
foreach ($m in ($mine | Sort-Object { $_.C[1] }, { $_.C[0] })) {
  $x = $m.C[0]; $y = $m.C[1]
  $atIni = $false
  foreach ($d in $drawn) { if ([Math]::Abs($d.X - $x) -le 2 -and [Math]::Abs($d.Y - $y) -le 2) { $atIni = $true; break } }
  $atShift = $false
  foreach ($d in $drawn) { if ([Math]::Abs($d.X - $x) -le 2 -and [Math]::Abs($d.Y - ($y + 300)) -le 2) { $atShift = $true; break } }
  if ($atIni) { $hit++ }; if ($atShift) { $hitShift++ }
  '{0,-28} {1,-22} {2,10} {3,10}' -f $m.Name, ("L{0} T{1} R{2} B{3}" -f $x,$y,$m.C[2],$m.C[3]), $(if($atIni){'DRAWN'}else{'-'}), $(if($atShift){'DRAWN'}else{'-'})
}
''
'declared={0}  land-on-art at INI rect={1}  land-on-art at rect+300y={2}' -f $mine.Count, $hit, $hitShift
$bmp.Dispose()
