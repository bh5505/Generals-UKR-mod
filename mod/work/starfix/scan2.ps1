$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

$f = "$w\mod\uk\Art\Textures\ukr_cb_logo.tga"
$img = ReadTga $f
Write-Output "cb_logo: $($img.W)x$($img.H)  (ReadTga returns TOP-DOWN order regardless of origin bit)"

# colour histogram, quantised to 8 levels per channel, report top 24
$h = @{}
for ($i = 0; $i -lt $img.Px.Length; $i++) {
  $p = $img.Px[$i]
  $a = ($p -shr 24) -band 0xFF
  $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
  $k = "{0},{1},{2},{3}" -f ([int]($r/8)*8), ([int]($g/8)*8), ([int]($b/8)*8), ([int]($a/8)*8)
  if ($h.ContainsKey($k)) { $h[$k]++ } else { $h[$k] = 1 }
}
Write-Output "`n--- top 20 quantised colours (r,g,b,a grouped to 8) ---"
$h.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 20 | ForEach-Object {
  "{0,-18} {1,8}  {2,6:P2}" -f $_.Key, $_.Value, ($_.Value / $img.Px.Length)
}

# where is the star? scan centre band
Write-Output "`n--- horizontal scanline through vertical centre (y=$([int]($img.H/2))), every 8px ---"
$y = [int]($img.H / 2)
$line = @()
for ($x = 0; $x -lt $img.W; $x += 8) {
  $p = $img.Px[$y * $img.W + $x]
  $r = ($p -shr 16) -band 0xFF; $g = ($p -shr 8) -band 0xFF; $b = $p -band 0xFF
  $line += ("{0}:{1:X2}{2:X2}{3:X2}" -f $x, $r, $g, $b)
}
Write-Output ($line -join ' ')
