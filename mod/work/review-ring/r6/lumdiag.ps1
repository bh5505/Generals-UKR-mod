$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$tex = Join-Path $root 'mod\uk\Art\Textures'
$w3d = Join-Path $root 'mod\uk\Art\W3D\UKRL2TANK.w3d'
$hide='UKRL2TANK.L2MISSLERACK01'
$r = Invoke-W3DRender -Model $w3d -TexDir $tex -Hide $hide -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Amb 0.62 -Key 0.78 -FillL 0.62 -Cap 255 -BgTone 2 -GroundBlur 0.8
$mm = Invoke-W3DRender -Model $w3d -TexDir $tex -Hide $hide -W 240 -H 192 -Az 205 -El 28 -Fill 0.90 -Amb 0.62 -Key 0.78 -FillL 0.62 -Cap 255 -BgTone 2 -GroundBlur 0.8 -Mask 1
$hist = New-Object int[] 256
$n=0; $s=0.0
for($i=0;$i -lt ($r.W*$r.H);$i++){
  if($mm.Px[$i*4] -gt 128){
    $l = 0.299*$r.Px[$i*4] + 0.587*$r.Px[$i*4+1] + 0.114*$r.Px[$i*4+2]
    $hist[[int][Math]::Round($l)]++; $n++; $s+=$l
  }
}
Write-Host ("subject px={0} meanLum={1:N1}" -f $n,($s/[Math]::Max(1,$n)))
Write-Host "histogram (bucket of 16):"
for($b=0;$b -lt 16;$b++){ $c=0; for($k=$b*16;$k -lt ($b+1)*16;$k++){$c+=$hist[$k]}; if($c -gt 0){ Write-Host ("  {0,3}-{1,3} : {2,5}  {3}" -f ($b*16),(($b+1)*16-1),$c,('#'*[int](40.0*$c/[Math]::Max(1,$n)))) } }
