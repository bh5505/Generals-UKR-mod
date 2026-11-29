$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
. (Join-Path $root 'tools\W3DRender.ps1')
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
# Sample the SAME uv points from the real texture and report their mean luminance
$tex = Join-Path $root 'mod\uk\Art\Textures'
$names = @('ukr_uvlitetank.tga','ukr_uvscorpion_m.tga','ukr_l1cage_std.tga','ukr_nvtreads.tga','ukr_housecolor2.tga','ukr_extnkmzl01.tga')
foreach($n in $names){
  $p = Join-Path $tex $n
  if(-not (Test-Path $p)){ Write-Host ("$n MISSING"); continue }
  $im = [R6Img.Img]::Load($p)
  $W=$im.W;$H=$im.H
  # region actually used by the tank UVs (u 0..1, v 0..1 for the chassis) plus the small windows seen
  $s=0.0;$c=0
  for($y=0;$y -lt $H;$y++){ for($x=0;$x -lt $W;$x++){ $s+=$im.Lum($y*$W+$x); $c++ } }
  Write-Host ("{0,-22} {1,3}x{2,-3} meanLum {3,6:N1}" -f $n,$W,$H,($s/$c))
}
