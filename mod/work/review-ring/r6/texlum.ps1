$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
foreach($t in @('ukr_uvlitetank','ukr_uvscorpion_m','ukr_l1cage_std','ukr_nvtreads','ukr_housecolor2','ukr_extnkmzl01')){
  $p = Join-Path $root ('mod\uk\Art\Textures\' + $t + '.tga')
  if(-not (Test-Path $p)){ Write-Host ("{0} MISSING" -f $t); continue }
  $im=[R6Img.Img]::Load($p)
  $n=$im.W*$im.H; $s=0.0; $mn=255.0; $mx=0.0
  for($i=0;$i -lt $n;$i++){ $l=$im.Lum($i); $s+=$l; if($l -lt $mn){$mn=$l}; if($l -gt $mx){$mx=$l} }
  Write-Host ("{0,-22} {1,3}x{2,-3} meanLum {3,6:N1}  min {4:N0}  max {5:N0}" -f $t,$im.W,$im.H,($s/$n),$mn,$mx)
}
