$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$img = ReadTga "$w\mod\uk\Art\Textures\ukr_cb_logo.tga"
$W = $img.W; $H = $img.H; $px = $img.Px

Write-Output "=== ALL gold in x[40..100] y[30..80], 1 char = 1px ==="
Write-Output "    0123456789012345678901234567890123456789012345678901234567890"
for ($y = 30; $y -le 80; $y++) {
  $sb = New-Object System.Text.StringBuilder
  for ($x = 40; $x -le 100; $x++) {
    $p = $px[$y*$W+$x]
    $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
    if (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60)) { [void]$sb.Append('#') }
    else { [void]$sb.Append('.') }
  }
  Write-Output ("{0,3}|{1}" -f $y, $sb.ToString())
}

Write-Output ""
Write-Output "=== luminance ramp (same window), ' '=dark '@'=bright ==="
$ramp = ' .:-=+*oO#@'
for ($y = 30; $y -le 80; $y++) {
  $sb = New-Object System.Text.StringBuilder
  for ($x = 40; $x -le 100; $x++) {
    $p = $px[$y*$W+$x]
    $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
    $L = [int](0.299*$r + 0.587*$g + 0.114*$b)
    $i = [math]::Min(10, [int]($L / 25.6))
    [void]$sb.Append($ramp[$i])
  }
  Write-Output ("{0,3}|{1}" -f $y, $sb.ToString())
}
