$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$refs = @(
  @{C='G'; R=0xDD; Gc=0xAE; B=0x25},
  @{C='B'; R=0x22; Gc=0x3B; B=0x63},
  @{C='O'; R=0x24; Gc=0x26; B=0x11},
  @{C='K'; R=0x00; Gc=0x00; B=0x00},
  @{C='n'; R=0x1C; Gc=0x1F; B=0x0E}
)
function ClassifyPx($r,$g,$b) {
  $best='?'; $bd=1e9
  foreach ($rf in $refs) {
    $dr=$r-$rf.R; $dg=$g-$rf.Gc; $db=$b-$rf.B
    $d = $dr*$dr+$dg*$dg+$db*$db
    if ($d -lt $bd) { $bd=$d; $best=$rf.C }
  }
  return $best
}

$img = ReadTga (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga')
$IW=$img.W
$hdr = ''
for ($i=0; $i -lt 65; $i++) { $hdr += [string]($i % 10) }
Write-Output "=== ukr_cb_logo (x from 38) 1char=1px ==="
Write-Output ("    " + $hdr)
for ($y=26; $y -le 84; $y++) {
  $sb=New-Object System.Text.StringBuilder
  for ($xx=38; $xx -le 102; $xx++) {
    $p=$img.Px[$y*$IW+$xx]
    [void]$sb.Append((ClassifyPx (($p -shr 16)-band 0xFF) (($p -shr 8)-band 0xFF) ($p -band 0xFF)))
  }
  Write-Output ([string]::Format("{0,3}|{1}", $y, $sb.ToString()))
}

