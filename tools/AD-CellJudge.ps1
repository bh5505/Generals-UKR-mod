# AD-CellJudge.ps1 - art-director cell judge.
# 1. classifies every MappedImage cell by ROLE (ButtonImage = command-button cameo,
#    SelectPortrait = info-panel portrait, ScienceImage/UpgradeImage = icon, etc.)
# 2. measures each cell numerically (colours, mean luminance, dominant share, edge density)
# 3. writes a SMALL montage (never a full sheet) for eye judgement
# Pure ASCII, read-only against the shipped sheets.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Names   = '',
  [string]$Out     = 'FOR REVIEW\ad-judge.png',
  [int]$TargetH    = 132,
  [int]$Cols       = 6,
  [string]$CsvOut  = 'mod\work\review-ring\AD-cell-judge.csv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Drawing
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$iniDir = Join-Path $root 'mod\uk\Data\INI'

# ---------------------------------------------------------------- role index
$roleIndex = @{}     # cell name -> sorted set of roles
$roleFiles = @{}     # cell name -> files
$files = @(Get-ChildItem $iniDir -Recurse -Filter '*.ini')
$roleRe = '(ButtonImage|SelectPortrait|GeneralImage|ScienceImage|UpgradeImage|UnitImage|EncyclopediaImage|ButtonImage)\s*=\s*(\S+)'
foreach ($f in $files) {
  if ($f.FullName -eq (Join-Path $root $IniPath)) { continue }
  foreach ($line in [IO.File]::ReadLines($f.FullName)) {
    $m = [regex]::Match($line, $roleRe)
    if (-not $m.Success) { continue }
    $role = $m.Groups[1].Value
    $name = $m.Groups[2].Value
    if ($name -notmatch '^[A-Za-z]') { continue }
    if (-not $roleIndex.ContainsKey($name)) {
      $roleIndex[$name] = @{}
      $roleFiles[$name] = @{}
    }
    $roleIndex[$name][$role] = 1
    $roleFiles[$name][$f.Name] = 1
  }
}

# ---------------------------------------------------------------- cells
$rects = @{}
$cur = $null
foreach ($line in [IO.File]::ReadLines((Join-Path $root $IniPath))) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0; t=0; r=0; b=0 }; continue }
  if ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
    }
    elseif ($line -match '^\s*End\s*$') { $rects[$cur.n] = $cur; $cur = $null }
  }
}

function ReadTgaTop([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256 * [int]$b[13]
  $h = [int]$b[14] + 256 * [int]$b[15]
  $d = [int]($b[16] / 8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $px = New-Object 'int[]' ($w * $h)
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + (($sy * $w) + $x) * $d
      $px[$y * $w + $x] = (255 -shl 24) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o]
    }
  }
  return @{ W = $w; H = $h; Px = $px }
}

$sheets = @{}
function Get-Cell($n) {
  if (-not $rects.ContainsKey($n)) { return $null }
  $im = $rects[$n]
  if (-not $sheets.ContainsKey($im.tex)) {
    $p = Join-Path $texDir $im.tex
    if (-not (Test-Path $p)) { return $null }
    $sheets[$im.tex] = ReadTgaTop $p
  }
  $s = $sheets[$im.tex]
  $sw = $im.r - $im.l; $sh = $im.b - $im.t
  if ($sw -le 0 -or $sh -le 0) { return $null }
  $px = New-Object 'int[]' ($sw * $sh)
  for ($y = 0; $y -lt $sh; $y++) {
    for ($x = 0; $x -lt $sw; $x++) { $px[$y*$sw+$x] = $s.Px[($im.t+$y)*$s.W + ($im.l+$x)] }
  }
  return @{ W=$sw; H=$sh; Px=$px; Sheet=$im.tex }
}

# ---------------------------------------------------------------- name list
$list = @()
if ($Names) { $list = @($Names -split ',' | Where-Object { $_ }) }
else { $list = @($rects.Keys | Sort-Object) }

# ---------------------------------------------------------------- measure
$rows = @()
$cells = @{}
foreach ($n in $list) {
  $c = Get-Cell $n
  if (-not $c) { continue }
  $cells[$n] = $c
  $colset = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $sum = 0.0; $npx = 0
  for ($i = 0; $i -lt $c.Px.Length; $i++) {
    $v = $c.Px[$i]
    $k = $v -band 0xFFFFFF
    if ($colset.ContainsKey($k)) { $colset[$k] = $colset[$k] + 1 } else { $colset[$k] = 1 }
    $r = ($v -shr 16) -band 0xFF; $g = ($v -shr 8) -band 0xFF; $b2 = $v -band 0xFF
    $sum += 0.299*$r + 0.587*$g + 0.114*$b2
    $npx++
  }
  $maxc = 0
  foreach ($kv in $colset.GetEnumerator()) { if ($kv.Value -gt $maxc) { $maxc = $kv.Value } }
  # edge density: mean abs luma gradient over 4-neighbours
  $esum = 0.0; $ecnt = 0
  for ($y = 0; $y -lt $c.H; $y++) {
    for ($x = 0; $x -lt $c.W; $x++) {
      $v0 = $c.Px[$y*$c.W+$x]
      $l0 = 0.299*(($v0 -shr 16) -band 0xFF) + 0.587*(($v0 -shr 8) -band 0xFF) + 0.114*($v0 -band 0xFF)
      if ($x + 1 -lt $c.W) {
        $v1 = $c.Px[$y*$c.W+$x+1]
        $l1 = 0.299*(($v1 -shr 16) -band 0xFF) + 0.587*(($v1 -shr 8) -band 0xFF) + 0.114*($v1 -band 0xFF)
        $esum += [Math]::Abs($l1 - $l0); $ecnt++
      }
      if ($y + 1 -lt $c.H) {
        $v2 = $c.Px[($y+1)*$c.W+$x]
        $l2 = 0.299*(($v2 -shr 16) -band 0xFF) + 0.587*(($v2 -shr 8) -band 0xFF) + 0.114*($v2 -band 0xFF)
        $esum += [Math]::Abs($l2 - $l0); $ecnt++
      }
    }
  }
  $edge = if ($ecnt -gt 0) { $esum / $ecnt } else { 0 }
  $roles = ''
  if ($roleIndex.ContainsKey($n)) { $roles = (@($roleIndex[$n].Keys | Sort-Object) -join '|') }
  $rlf = ''
  if ($roleFiles.ContainsKey($n)) { $rlf = (@($roleFiles[$n].Keys | Sort-Object) -join ';') }
  $rows += [pscustomobject]@{
    Name=$n; Sheet=$c.Sheet; W=$c.W; H=$c.H
    Colours=$colset.Count
    MeanLum=[Math]::Round($sum/$npx,1)
    DomShare=[Math]::Round($maxc/$npx,3)
    Edge=[Math]::Round($edge,2)
    Roles=$roles
    RefFiles=$rlf
  }
}
$dirCsv = Split-Path (Join-Path $root $CsvOut) -Parent
if (-not (Test-Path $dirCsv)) { New-Item -ItemType Directory -Force -Path $dirCsv | Out-Null }
$rows | Export-Csv -Path (Join-Path $root $CsvOut) -NoTypeInformation -Encoding ASCII

# ---------------------------------------------------------------- montage
$meas = @{}
foreach ($r in $rows) { $meas[$r.Name] = $r }
$scales = @{}
foreach ($n in $cells.Keys) {
  $s = [int][Math]::Max(1, [Math]::Floor($TargetH / $cells[$n].H))
  $scales[$n] = $s
}
$cellWpx = 0; $cellHpx = 0
foreach ($n in $cells.Keys) {
  $w = $cells[$n].W * $scales[$n]
  $h = $cells[$n].H * $scales[$n]
  if ($w -gt $cellWpx) { $cellWpx = $w }
  if ($h -gt $cellHpx) { $cellHpx = $h }
}
$padX = 10; $labelH = 26
$slotW = $cellWpx + $padX
$slotH = $cellHpx + $labelH + 6
$colsN = [Math]::Min($Cols, [Math]::Max(1, $cells.Count))
$rowsN = [int][Math]::Ceiling($cells.Count / $colsN)
$bmp = New-Object System.Drawing.Bitmap -ArgumentList (($slotW * $colsN) + 12), (($slotH * $rowsN) + 12)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,14,15,18))
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 8
$brush = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,205,205,210))
$brushDim = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,140,200,140))

$i = 0
foreach ($n in $cells.Keys) {
  $cx = ($i % $colsN) * $slotW + 6
  $cy = [int][Math]::Floor($i / $colsN) * $slotH + 6
  $c = $cells[$n]; $sc = $scales[$n]
  for ($y = 0; $y -lt $c.H; $y++) {
    for ($x = 0; $x -lt $c.W; $x++) {
      $v = $c.Px[$y*$c.W+$x]
      $col = [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF)
      for ($sy = 0; $sy -lt $sc; $sy++) {
        for ($sx = 0; $sx -lt $sc; $sx++) {
          $bmp.SetPixel($cx + $x*$sc + $sx, $cy + $y*$sc + $sy, $col)
        }
      }
    }
  }
  $lab = '{0} {1}x{2} c{3}' -f $n, $c.W, $c.H, $meas[$n].Colours
  $g.DrawString($lab, $font, $brush, $cx, ($cy + $c.H*$sc + 2))
  $lab2 = 'lum {0} dom {1}' -f $meas[$n].MeanLum, $meas[$n].DomShare
  $g.DrawString($lab2, $font, $brushDim, $cx, ($cy + $c.H*$sc + 13))
  $i++
}
$g.Dispose()
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if ($od -and -not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$bmp.Save($outFull, [System.Drawing.Imaging.ImageFormat]::Png)
$sz = (Get-Item $outFull).Length
$bmp.Dispose()

'=== AD cell judge ==='
'   cells measured : {0}' -f $rows.Count
'   montage        : {0} ({1} KB)' -f $Out, [int]($sz/1024)
'   csv            : {0}' -f $CsvOut
''
foreach ($r in ($rows | Sort-Object Name)) {
  '{0,-30} {1,-6} c={2,-4} lum={3,-5} dom={4,-5} edge={5,-5} {6}' -f `
    $r.Name, ("{0}x{1}" -f $r.W,$r.H), $r.Colours, $r.MeanLum, $r.DomShare, $r.Edge, $r.Roles
}
