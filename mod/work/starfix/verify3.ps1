$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

function IsGold($p) {
  $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
  return (($r -gt 130) -and ($g -gt 100) -and ($b -lt 135) -and (($r-$b) -gt 60))
}

$o = ReadTga (Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga')
$n = ReadTga (Join-Path $ROOT 'mod\work\starfix\out\ukr_cb_logo.orig.tga')
$IW=$o.W; $IH=$o.H

# ---- changed pixels: where are they relative to the device centroid? ----
$CX=70.0; $CY=55.43
$changed = 0; $maxR = 0.0
$cxSeen = @{}
for ($y=0;$y -lt $IH;$y++){ for($x=0;$x -lt $IW;$x++){
  $i=$y*$IW+$x
  if ($o.Px[$i] -eq $n.Px[$i]) { continue }
  $changed++
  $d=[math]::Sqrt([math]::Pow($x-$CX,2)+[math]::Pow($y-$CY,2))
  if ($d -gt $maxR) { $maxR = $d }
}}
Write-Output ("changed pixels: {0}   max distance from device centroid: {1:N1}px" -f $changed,$maxR)

# ---- render the OUTPUT glyph only, 1px, x 50..92 y 22..88 ----
Write-Output ""
Write-Output "=== OUTPUT glyph region (1 char = 1 px), gold only ==="
$hdr=''; for($i=0;$i -lt 43;$i++){ $hdr += [string]($i%10) }
Write-Output ("     " + $hdr)
for ($y=22; $y -le 88; $y++) {
  $sb=New-Object System.Text.StringBuilder
  for ($x=50; $x -le 92; $x++) {
    if (IsGold $n.Px[$y*$IW+$x]) { [void]$sb.Append('#') } else { [void]$sb.Append('.') }
  }
  Write-Output ([string]::Format("{0,4}|{1}", $y, $sb.ToString()))
}
