# AD-BeforeAfter.ps1 - render a shipped-vs-current comparison for a set of cells, at 1x and
# a modest zoom, so a change can be judged by eye without loading any full sheet.
# "before" reads the pre-change INI backup's rects; "after" reads the live INI.
# Pure ASCII. Read-only.
param(
  [string]$Names = 'ukr_upg_salvage,ukr_upg_ap,ukr_upg_armour,ukr_upg_cbt,ukr_upg_fibre,ukr_unit_fpv',
  [string]$AfterIni  = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$BeforeIni = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI.pre-ad-repoint.bak',
  [string]$Out = 'FOR REVIEW\ad-before-after.png',
  [int]$Zoom = 4
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Add-Type -AssemblyName System.Drawing
$texDir = Join-Path $root 'mod\uk\Art\Textures'

function Read-Rects([string]$p) {
  $h = @{}
  $cur = $null
  foreach ($line in [IO.File]::ReadLines((Join-Path $root $p))) {
    if ($line -match '^\s*MappedImage\s+(\S+)') { $cur = @{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 }; continue }
    if ($cur) {
      if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex = $Matches[1] }
      elseif ($line -match 'Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
        $cur.l=[int]$Matches[1]; $cur.t=[int]$Matches[2]; $cur.r=[int]$Matches[3]; $cur.b=[int]$Matches[4]
      }
      elseif ($line -match '^\s*End\s*$') { $h[$cur.n] = $cur; $cur = $null }
    }
  }
  return $h
}
$before = Read-Rects $BeforeIni
$after  = Read-Rects $AfterIni

$sheets = @{}
function Get-Sheet([string]$tex) {
  if ($sheets.ContainsKey($tex)) { return $sheets[$tex] }
  $b = [IO.File]::ReadAllBytes((Join-Path $texDir $tex))
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $d = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $rgb = New-Object 'int[]' ($w*$h)
  for ($yy = 0; $yy -lt $h; $yy++) {
    $sy = if ($top) { $yy } else { $h-1-$yy }
    for ($xx = 0; $xx -lt $w; $xx++) {
      $o = $off + (($sy*$w)+$xx)*$d
      $rgb[$yy*$w+$xx] = (([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o])
    }
  }
  $sheets[$tex] = @{ W=$w; H=$h; Rgb=$rgb }
  return $sheets[$tex]
}

function Colours-Of($im) {
  $s = Get-Sheet $im.tex
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($yy = $im.t; $yy -lt $im.b; $yy++) {
    for ($xx = $im.l; $xx -lt $im.r; $xx++) { [void]$set.Add($s.Rgb[$yy*$s.W+$xx]) }
  }
  return $set.Count
}

$list = @($Names -split ',' | Where-Object { $_ })
$cw = 60; $chh = 48
$labH = 30
# per row: label | BEFORE | AFTER
$rowW = 150 + 2*($cw*$Zoom) + 30
$rowH = $chh*$Zoom + $labH
$bmp = New-Object System.Drawing.Bitmap -ArgumentList $rowW, ($rowH*$list.Count + 30)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,12,12,14))
$fontB = New-Object System.Drawing.Font -ArgumentList 'Consolas', 10, ([System.Drawing.FontStyle]::Bold)
$font = New-Object System.Drawing.Font -ArgumentList 'Consolas', 9
$white = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,235,235,240))
$grey  = New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,150,150,160))
$g.DrawString('BEFORE (shipped)', $fontB, $grey, 150, 8)
$g.DrawString('AFTER (fix)', $fontB, $grey, (150 + $cw*$Zoom + 20), 8)

$yi = 0
foreach ($n in $list) {
  $y0 = 30 + $yi*$rowH
  if (-not $before.ContainsKey($n) -or -not $after.ContainsKey($n)) { $yi++; continue }
  $g.DrawString($n, $fontB, $white, 6, ($y0 + 10))
  $bc = Colours-Of $before[$n]
  $g.DrawString(('cfg {0}' -f $bc), $font, $grey, 6, ($y0 + 26))
  $ac = Colours-Of $after[$n]
  $g.DrawString(('cfg {0}' -f $ac), $font, $white, 6, ($y0 + 38))
  foreach ($pair in @(@{ im=$before[$n]; x=150 }, @{ im=$after[$n]; x=(150+$cw*$Zoom+20) })) {
    $im = $pair.im
    $s = Get-Sheet $im.tex
    for ($yy = $im.t; $yy -lt $im.b; $yy++) {
      for ($xx = $im.l; $xx -lt $im.r; $xx++) {
        $v = $s.Rgb[$yy*$s.W+$xx]
        $col = [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF)
        for ($zy = 0; $zy -lt $Zoom; $zy++) {
          for ($zx = 0; $zx -lt $Zoom; $zx++) {
            $px = $pair.x + ($xx-$im.l)*$Zoom + $zx
            $py = $y0 + ($yy-$im.t)*$Zoom + $zy
            if ($px -lt $bmp.Width -and $py -lt $bmp.Height) { $bmp.SetPixel($px, $py, $col) }
          }
        }
      }
    }
  }
  $yi++
}
$g.Dispose()
$outFull = Join-Path $root $Out
$od = Split-Path $outFull -Parent
if ($od -and -not (Test-Path $od)) { New-Item -ItemType Directory -Force -Path $od | Out-Null }
$bmp.Save($outFull, [System.Drawing.Imaging.ImageFormat]::Png)
$sz = (Get-Item $outFull).Length
$bmp.Dispose()
'before/after for {0} cells -> {1} ({2} KB)' -f $list.Count, $Out, [int]($sz/1024)
