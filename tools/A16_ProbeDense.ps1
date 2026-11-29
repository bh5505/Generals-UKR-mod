# A16_ProbeDense.ps1 - recursive MappedImage ink probe with dense sampling + brightness stats.
# ProbeMappedRects.ps1 only reads MapDir non-recursively (so it silently checked 0 rects after the
# move to HandCreated\) and its 12x12 grid can miss small glyphs. This does full-rect scanning.
param(
  [string]$MapDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [int]$OnlyW = 0, [int]$OnlyH = 0
)
$ErrorActionPreference = 'Stop'

function LoadTga([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $idLen = $b[0]; $type = $b[2]; $bpp = $b[16]; $desc = $b[17]
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  if ($bpp -ne 32 -or $type -ne 2) { return $null }
  return @{ W=$w; H=$h; Data=$b; Start=(18+$idLen); TopDown=(($desc -band 0x20) -ne 0) }
}

$cache = @{}
$rows = New-Object System.Collections.Generic.List[object]

foreach ($f in (Get-ChildItem $MapDir -Recurse -Include '*.ini','*.INI')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null; $tex = ''; $coords = ''; $ln = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $tex=''; $coords=''; $ln=$i+1; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)') { $tex = $matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$') { $coords = $matches[1].Trim() }
    if ($s -match '^\s*End\s*$') {
      if ($tex -and $coords) {
        $p = Join-Path $TexDir $tex
        if (Test-Path $p) {
          if (-not $cache.ContainsKey($p)) { $cache[$p] = LoadTga $p }
          $img = $cache[$p]
          if ($img) {
            $nums = @([regex]::Matches($coords,'-?\d+') | ForEach-Object { [int]$_.Value })
            if ($nums.Count -ge 4) {
              $l=$nums[0]; $t=$nums[1]; $r=$nums[2]; $b2=$nums[3]
              $sumR=0;$sumG=0;$sumB=0;$sumA=0;$n=0;$bright=0;$verydark=0
              for ($y=$t; $y -lt $b2; $y++) {
                for ($x=$l; $x -lt $r; $x++) {
                  if ($x -lt 0 -or $y -lt 0 -or $x -ge $img.W -or $y -ge $img.H) { continue }
                  $row = if ($img.TopDown) { $y } else { $img.H-1-$y }
                  $o = $img.Start + ($row*$img.W+$x)*4
                  if ($o+3 -ge $img.Data.Length) { continue }
                  $bb=$img.Data[$o]; $gg=$img.Data[$o+1]; $rr=$img.Data[$o+2]; $aa=$img.Data[$o+3]
                  $n++; $sumR+=$rr; $sumG+=$gg; $sumB+=$bb; $sumA+=$aa
                  if (($rr+$gg+$bb) -gt 60) { $bright++ }
                  if (($rr+$gg+$bb) -lt 30) { $verydark++ }
                }
              }
              if ($n -gt 0) {
                $rows.Add([pscustomobject]@{
                  Name=$cur; File=$f.Name; Line=$ln; Tex=$tex; Coords=$coords
                  Rect=('{0},{1}-{2},{3}' -f $l,$t,$r,$b2); Px=$n
                  MeanR=[int]($sumR/$n); MeanG=[int]($sumG/$n); MeanB=[int]($sumB/$n)
                  MeanA=[int]($sumA/$n)
                  PctBright=[int]($bright*100/$n); PctVeryDark=[int]($verydark*100/$n)
                })
              }
            }
          }
        }
      }
      $cur = $null
    }
  }
}

'=== A16 dense MappedImage probe ==='
"images probed : $($rows.Count)"
''

$ink = @($rows | Where-Object { $_.PctBright -lt 4 })
"rects with < 4% ink : $($ink.Count)"
if ($ink.Count) {
  '--- LOW/NO INK ---'
  $ink | Sort-Object PctBright | ForEach-Object {
    '  {0,-26} {1,-22} meanRGB({2,3},{3,3},{4,3}) A{5,3} ink{6,2}% dark{7,3}%  {8}' -f `
      $_.Name, $_.Rect, $_.MeanR, $_.MeanG, $_.MeanB, $_.MeanA, $_.PctBright, $_.PctVeryDark, $_.Tex
  }
  ''
}

'--- per-texture worst offenders (sorted) ---'
$rows | Sort-Object PctBright | Select-Object -First 25 | ForEach-Object {
  '  {0,-26} ink{1,3}% meanRGB({2,3},{3,3},{4,3}) {5}' -f $_.Name,$_.PctBright,$_.MeanR,$_.MeanG,$_.MeanB,$_.Tex
}
''
'--- per-texture mean ---'
$rows | Group-Object Tex | ForEach-Object {
  $m = ($_.Group | Measure-Object PctBright -Average).Average
  '  {0,-26} images={1,-3} avgInk={2:N1}%' -f $_.Name, $_.Count, $m
}
