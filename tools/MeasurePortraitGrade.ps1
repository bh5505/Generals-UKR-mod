# MeasurePortraitGrade.ps1 - did the grade actually neutralise the desert, cell by cell?
#
# WHY: the first contact sheet showed buildings still sitting on bright orange sand with a blue
# sky. "Orange-ness" is the exact signal CGrade is supposed to remove, so if it survives, the grade
# is not doing its job at this size. This measures it rather than arguing about it.
#
# Metric: mean of COrangeW (the same function the grade uses) over the cell, and mean HSV
# saturation. A graded plate should sit clearly below the base plate.
param(
  [string]$Sheet = 'C:\Users\libby\Default Project\mod\uk\Art\Textures\ukr_ui_portraits.tga',
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\ui\base',
  [string]$Frag = 'C:\Users\libby\Default Project\mod\work\ui\portraits-mappedimages.ini',
  [int]$CellW = 120, [int]$CellH = 96
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'UiArt.ps1')
. (Join-Path $PSScriptRoot 'UiCameo.ps1')
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

$sheetImg = ReadTga $Sheet

# parse the fragment to get key -> coords + source
$ent = @()
$lines = [System.IO.File]::ReadAllLines($Frag)
$curName = $null; $co = $null; $src = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*;\s*(\S+)\s+<-\s+was\s+(\S+)') { $src = $matches[2]; $srcObj = $matches[1] }
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $curName = $matches[1]; $co = $null }
  if ($lines[$i] -match '^\s*Coords\s*=\s*(.+)') { $co = $matches[1] }
  if ($lines[$i] -match '^\s*End\s*$' -and $curName) {
    $ent += [pscustomobject]@{ Name = $curName; Coords = $co; Was = $src; Obj = $srcObj }
    $curName = $null
  }
}

# base index
$baseIdx = @{}
foreach ($f in (Get-ChildItem 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages' -Recurse -Filter *.ini)) {
  $l2 = [System.IO.File]::ReadAllLines($f.FullName); $c2 = $null
  for ($j = 0; $j -lt $l2.Count; $j++) {
    $t = $l2[$j] -replace '\s*;.*$', ''
    if ($t -match '^\s*MappedImage\s+(\S+)') { $c2 = $matches[1]; $baseIdx[$c2] = @{ T='';L=0;tp=0;R=0;B=0 }; continue }
    if (-not $c2) { continue }
    if ($t -match '^\s*Texture\s*=\s*(\S+)') { $baseIdx[$c2].T = $matches[1] }
    if ($t -match '^\s*Coords\s*=\s*(.+)$') { $n=@([regex]::Matches($matches[1],'-?\d+')|%{[int]$_.Value}); if($n.Count -ge 4){$baseIdx[$c2].L=$n[0];$baseIdx[$c2].tp=$n[1];$baseIdx[$c2].R=$n[2];$baseIdx[$c2].B=$n[3]} }
    if ($t -match '^\s*End\s*$') { $c2 = $null }
  }
}

function Stats($img, [int]$l, [int]$tp, [int]$w, [int]$h) {
  $so = 0.0; $ss = 0.0; $sl = 0.0; $n = 0
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $img.Px[($tp + $y) * $img.W + ($l + $x)]
      $r = ($c -shr 16) -band 0xFF; $g = ($c -shr 8) -band 0xFF; $b = $c -band 0xFF
      $so += (COrangeW $r $g $b)
      $mx = [Math]::Max($r, [Math]::Max($g, $b)); $mn = [Math]::Min($r, [Math]::Min($g, $b))
      if ($mx -gt 0) { $ss += ($mx - $mn) / [double]$mx }
      $sl += 0.299*$r + 0.587*$g + 0.114*$b
      $n++
    }
  }
  return @{ O = $so/$n; S = $ss/$n; L = $sl/$n }
}

'{0,-28} {1,8} {2,8} {3,8} {4,8} {5,8} {6,8}' -f 'name','baseO','gradO','baseS','gradS','baseL','gradL'
$dO = @()
foreach ($e in $ent) {
  $n = @([regex]::Matches($e.Coords, '-?\d+') | ForEach-Object { [int]$_.Value })
  $g = Stats $sheetImg $n[0] $n[1] $CellW $CellH
  $bo = ''; $bs = ''; $bl = ''
  if ($e.Was -and $baseIdx.ContainsKey($e.Was)) {
    $bi = $baseIdx[$e.Was]
    $bimg = ReadTga (Join-Path $BaseDir $bi.T)
    $bw = $bi.R - $bi.L; $bh = $bi.B - $bi.tp
    $bst = Stats $bimg $bi.L $bi.tp $bw $bh
    $bo = $bst.O; $bs = $bst.S; $bl = $bst.L
    $dO += ($bst.O - $g.O)
  }
  '{0,-28} {1,8:N3} {2,8:N3} {3,8:N3} {4,8:N3} {5,8:N1} {6,8:N1}' -f ($e.Name -replace 'UkrPortrait_',''), $bo, $g.O, $bs, $g.S, $bl, $g.L
}
''
"mean orange-ness removed on restyled cells: $([Math]::Round((($dO|Measure-Object -Average).Average),3))"
'(0 = the grade did nothing; a desert plate should drop by 0.15 or more)'
