$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
. (Join-Path $ROOT 'tools\DdsOps.ps1')

$pairs = @(
  @{N='ukr_cb_logo.tga';      A=(Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_logo.tga');
    B=(Join-Path $ROOT 'mod\work\starfix\ukr_cb_logo.orig.tga'); CX=70.0; CY=54.5; RX=48.5; RY=39.0},
  @{N='ukr_ui_factionpage.tga';A=(Join-Path $ROOT 'mod\uk\Art\Textures\ukr_ui_factionpage.tga');
    B=(Join-Path $ROOT 'mod\work\starfix\ukr_ui_factionpage.orig.tga'); CX=398.5; CY=297.0; RX=278.0; RY=213.5}
)
foreach($p in $pairs){
  $a=ReadTga $p.A; $b=ReadTga $p.B
  if($a.W -ne $b.W -or $a.H -ne $b.H){ Write-Output "$($p.N): SIZE MISMATCH"; continue }
  $W=$a.W
  $changed=0; $ring=0; $outside=0
  for($y=0;$y -lt $a.H;$y++){ for($x=0;$x -lt $W;$x++){
    $i=$y*$W+$x
    if($a.Px[$i] -eq $b.Px[$i]){ continue }
    $changed++
    $rho=[math]::Sqrt([math]::Pow(($x-$p.CX)/$p.RX,2)+[math]::Pow(($y-$p.CY)/$p.RY,2))
    if($rho -gt 0.80){ $ring++ }
    if($rho -gt 1.02){ $outside++ }
  }}
  $ba=[System.IO.File]::ReadAllBytes($p.A); $bb=[System.IO.File]::ReadAllBytes($p.B)
  $hdrSame=$true; for($k=0;$k -lt 18;$k++){ if($ba[$k] -ne $bb[$k]){ $hdrSame=$false } }
  $amin=255;$az=0
  for($i=0;$i -lt $a.Px.Length;$i++){ $al=($a.Px[$i] -shr 24)-band 0xFF; if($al -lt $amin){$amin=$al}; if($al -eq 0){$az++} }
  Write-Output ("{0}" -f $p.N)
  Write-Output ("  changed={0} of {1} ({2:P3})   in outer wreath(rho>0.80)={3}   outside disc(rho>1.02)={4}" -f $changed,$a.Px.Length,($changed/[double]$a.Px.Length),$ring,$outside)
  Write-Output ("  18-byte header identical={0}  desc=0x{1:X2}  bytes {2} -> {3}  alpha min={4} zero={5}" -f $hdrSame,$ba[17],$bb.Length,$ba.Length,$amin,$az)
}
