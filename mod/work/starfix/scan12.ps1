$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
. "$w\tools\DdsOps.ps1"

# 1. What was in the pre-grok backup (desc 0x08 = WriteTga32 signature)?
$pre = "$w\mod\work\art\backup-before-grok\ukr_cb_logo.tga"
if (Test-Path $pre) {
  $img = ReadTga $pre
  $W=$img.W;$H=$img.H;$px=$img.Px
  Write-Output "=== backup-before-grok\ukr_cb_logo.tga  ${W}x${H} : alpha/luminance map, 1 char=2x2 ==="
  $ramp=' .:-=+*oO#@'
  for($y=0;$y -lt $H;$y+=2){
    $sb=New-Object System.Text.StringBuilder
    for($x=0;$x -lt $W;$x+=2){
      $p=$px[$y*$W+$x]; $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
      $L=[int](0.299*$r+0.587*$g+0.114*$b)
      [void]$sb.Append($ramp[[math]::Min(10,[int]($L/25.6))])
    }
    Write-Output ("{0,4}|{1}" -f $y,$sb.ToString())
  }
}
