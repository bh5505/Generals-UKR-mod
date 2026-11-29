$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$files = @(
 'ukr_ui_UkrGeneral_blue.tga','ukr_ui_UkrHromGeneral_blue.tga',
 'ukr_ui_UkrMelnykGeneral_blue.tga','ukr_ui_UkrZelGeneral_blue.tga'
)
foreach ($f in $files) {
  $img = ReadTga (Join-Path $ROOT ("mod\uk\Art\Textures\" + $f))
  Write-Output ("===== $f  $($img.W)x$($img.H) =====")
  # luminance ascii, full 40x40 (1 char = 1 px)
  $ramp=' .:-=+*oO#@'
  for ($y=0; $y -lt $img.H; $y++) {
    $sb=New-Object System.Text.StringBuilder
    for ($x=0; $x -lt $img.W; $x++) {
      $p=$img.Px[$y*$img.W+$x]
      $r=($p -shr 16)-band 0xFF; $g=($p -shr 8)-band 0xFF; $b=$p-band 0xFF
      $L=[int](0.299*$r+0.587*$g+0.114*$b)
      [void]$sb.Append($ramp[[math]::Min(10,[int]($L/25.6))])
    }
    Write-Output $sb.ToString()
  }
  Write-Output ""
}
