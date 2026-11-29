# AD-emblem-192.ps1 -- source the faction emblem from ZelenskyPortrait_192.tga (a clean
# 192x192 circular emblem that is currently ORPHAN/dead data) instead of cropping the
# elliptical roundel out of ukr_cb_logo.tga. 192 -> 48 is a clean 4:1 box downscale.
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"
Add-Type -AssemblyName System.Drawing

$src = Join-Path $PSScriptRoot '..\..\uk\Art\Textures\ZelenskyPortrait_192.tga'
$img = ReadTga $src
$w = $img.W; $h = $img.H; $px = $img.Px
$dst = 48
$fac = [int]($w / $dst)      # 4

# box-average 4x4 -> 1px, keeping alpha
$out = New-Object 'int[]' ($dst * $dst)
$aZero = 0
for ($dy = 0; $dy -lt $dst; $dy++) {
  for ($dx = 0; $dx -lt $dst; $dx++) {
    $sr = 0.0; $sg = 0.0; $sb = 0.0; $sa = 0.0
    for ($oy = 0; $oy -lt $fac; $oy++) {
      $row = ($dy * $fac + $oy) * $w
      for ($ox = 0; $ox -lt $fac; $ox++) {
        $v = $px[$row + ($dx * $fac + $ox)]
        $sa += (($v -shr 24) -band 0xFF)
        $sr += (($v -shr 16) -band 0xFF); $sg += (($v -shr 8) -band 0xFF); $sb += ($v -band 0xFF)
      }
    }
    $n = $fac * $fac
    $ar = [int][Math]::Round($sr / $n); $ag = [int][Math]::Round($sg / $n); $ab = [int][Math]::Round($sb / $n)
    $aa = [int][Math]::Round($sa / $n)
    if ($aa -eq 0) { $aZero++ }
    $out[$dy * $dst + $dx] = ($aa -shl 24) -bor ($ar -shl 16) -bor ($ag -shl 8) -bor $ab
  }
}

$tga = Join-Path $PSScriptRoot 'UkrFactionEmblem48-C.tga'
WriteTga32 $tga $dst $dst $out
"WROTE $tga"

# measure
$cols = New-Object 'System.Collections.Generic.HashSet[int]'
$gold = 0; $blue = 0; $yell = 0; $dark = 0
for ($i = 0; $i -lt $out.Length; $i++) {
  $v = $out[$i]; $null = $cols.Add($v)
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  if (($r -gt 150) -and ($g -gt 115) -and ($b -lt 110) -and ($r -gt ($b + 70))) { $gold++ }
  elseif (($b -gt 70) -and ($b -gt ($r + 25))) { $blue++ }
  elseif (($r -gt 130) -and ($g -gt 130) -and ($b -lt 120)) { $yell++ }
  else { $dark++ }
}
$tot = $out.Length
"48x48: colours=$($cols.Count)  alphaZero=$aZero"
"  gold=$([math]::Round(100*$gold/$tot,1))%  blue=$([math]::Round(100*$blue/$tot,1))%  yellow=$([math]::Round(100*$yell/$tot,1))%  dark=$([math]::Round(100*$dark/$tot,1))%"

# edge energy
$esum = 0.0; $ec = 0
for ($y = 1; $y -lt ($dst - 1); $y++) {
  for ($x = 1; $x -lt ($dst - 1); $x++) {
    $l = @()
    foreach ($oy in -1, 0, 1) { foreach ($ox in -1, 0, 1) {
      $v = $out[($y + $oy) * $dst + ($x + $ox)]
      $l += ((($v -shr 16) -band 0xFF) * 0.3 + (($v -shr 8) -band 0xFF) * 0.59 + ($v -band 0xFF) * 0.11) } }
    $gx = ($l[0] + 2 * $l[3] + $l[6]) - ($l[2] + 2 * $l[5] + $l[8])
    $gy = ($l[0] + 2 * $l[1] + $l[2]) - ($l[6] + 2 * $l[7] + $l[8])
    $esum += [Math]::Sqrt($gx * $gx + $gy * $gy); $ec++
  }
}
"  edge energy = $([math]::Round($esum / $ec, 2))"

# png
$png = Join-Path $PSScriptRoot 'UkrFactionEmblem48-C.png'
$bmp = New-Object System.Drawing.Bitmap($dst, $dst)
for ($y = 0; $y -lt $dst; $y++) {
  for ($x = 0; $x -lt $dst; $x++) {
    $v = $out[$y * $dst + $x]
    $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
  }
}
$bmp.Save($png, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"WROTE $png"
