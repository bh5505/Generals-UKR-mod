$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
$d = Join-Path $here 'vtex'
New-Item -ItemType Directory -Force -Path $d | Out-Null
Copy-Item (Join-Path $root 'mod\uk\Art\Textures\ukr_*.tga') $d -Force
$N=256
$im=New-Object 'R6Img.Img'; $im.W=$N; $im.H=$N; $im.A=New-Object int[] ($N*$N)
for($y=0;$y -lt $N;$y++){
  # R varies ONLY with v; G and B constant
  $r=[int][Math]::Round($y/($N-1.0)*255)
  for($x=0;$x -lt $N;$x++){ $im.A[$y*$N+$x] = ([int64]0xFF000000 -bor ($r -shl 16) -bor (60 -shl 8) -bor 60) }
}
$tmp = Join-Path $d '_vonly.tga'
$im.SaveTga($tmp)
foreach($n in @('ukr_nvtreads.tga','ukr_housecolor2.tga','ukr_extnkmzl01.tga','ukr_uvlitetank.tga','ukr_uvscorpion_m.tga','ukr_l1cage_std.tga')){ Copy-Item $tmp (Join-Path $d $n) -Force }
Remove-Item $tmp
Write-Host "v-only texture set ready (R = v)"
