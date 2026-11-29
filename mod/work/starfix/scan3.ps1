$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

function Analyse([string]$path, [string]$label) {
  $img = ReadTga $path
  $W = $img.W; $H = $img.H; $px = $img.Px
  Write-Output "===== $label  ($W x $H) ====="

  # alpha stats
  $aMin = 255; $aMax = 0; $aZero = 0; $aFull = 0; $sum = 0
  for ($i = 0; $i -lt $px.Length; $i++) {
    $a = ($px[$i] -shr 24) -band 0xFF
    if ($a -lt $aMin) { $aMin = $a }
    if ($a -gt $aMax) { $aMax = $a }
    if ($a -eq 0) { $aZero++ }
    if ($a -eq 255) { $aFull++ }
    $sum += $a
  }
  "alpha: min=$aMin max=$aMax mean=$([math]::Round($sum/$px.Length,1)) zero=$aZero full=$aFull"

  # gold mask = warm bright pixels (r>140, g>110, b<120)
  $gx0 = $W; $gx1 = -1; $gy0 = $H; $gy1 = -1; $gcount = 0
  for ($y = 0; $y -lt $H; $y++) {
    for ($x = 0; $x -lt $W; $x++) {
      $p = $px[$y * $W + $x]
      $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
      if ($r -gt 140 -and $g -gt 110 -and $b -lt 130) {
        $gcount++
        if ($x -lt $gx0) { $gx0 = $x }; if ($x -gt $gx1) { $gx1 = $x }
        if ($y -lt $gy0) { $gy0 = $y }; if ($y -gt $gy1) { $gy1 = $y }
      }
    }
  }
  "gold pixels: $gcount  bbox x[$gx0..$gx1] y[$gy0..$gy1]  ($($gx1-$gx0+1) x $($gy1-$gy0+1))"

  # coarse map of the gold mask, 62 cols
  $cols = 62
  $cw = [math]::Max(1, [int][math]::Ceiling($W / $cols))
  $rows = [int][math]::Ceiling($H / $cw)
  Write-Output "--- gold mask map (cell = ${cw}x${cw}px, '#'>=40% gold, '+'>=10%, '.'>0) ---"
  for ($ry = 0; $ry -lt $rows; $ry++) {
    $sb = New-Object System.Text.StringBuilder
    for ($cx = 0; $cx -lt $cols; $cx++) {
      $c = 0; $t = 0
      for ($yy = $ry * $cw; $yy -lt [math]::Min(($ry+1)*$cw, $H); $yy++) {
        for ($xx = $cx * $cw; $xx -lt [math]::Min(($cx+1)*$cw, $W); $xx++) {
          $p = $px[$yy * $W + $xx]
          $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
          $t++
          if ($r -gt 140 -and $g -gt 110 -and $b -lt 130) { $c++ }
        }
      }
      $f = if ($t -gt 0) { $c / $t } else { 0 }
      $ch = if ($f -ge 0.40) { '#' } elseif ($f -ge 0.10) { '+' } elseif ($f -gt 0) { '.' } else { ' ' }
      [void]$sb.Append($ch)
    }
    Write-Output ("{0,4}|{1}" -f ($ry * $cw), $sb.ToString())
  }
  Write-Output ""
}

Analyse "$w\mod\uk\Art\Textures\ukr_cb_logo.tga" "ukr_cb_logo (Command Bar logo)"
