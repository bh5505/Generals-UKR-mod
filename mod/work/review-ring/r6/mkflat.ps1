$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
$d = Join-Path $root 'mod\work\review-ring\r6\flattex'
New-Item -ItemType Directory -Force -Path $d | Out-Null
Copy-Item (Join-Path $root 'mod\uk\Art\Textures\ukr_*.tga') $d -Force
# flat mid-grey 128 everywhere
$im = New-Object 'R6Img.Img'; $im.W=128; $im.H=128; $im.A=New-Object int[] (128*128)
for($i=0;$i -lt $im.A.Length;$i++){ $im.A[$i] = [int64]0xFF000000 -bor (128 -shl 16) -bor (128 -shl 8) -bor 128 }
$tmp = Join-Path $d '_flat.tga'
$im.SaveTga($tmp)
foreach($n in @('ukr_nvtreads.tga','ukr_housecolor2.tga','ukr_extnkmzl01.tga','ukr_uvlitetank.tga','ukr_uvscorpion_m.tga','ukr_l1cage_std.tga')){ Copy-Item $tmp (Join-Path $d $n) -Force }
Remove-Item $tmp
Write-Host ("flat texture dir: " + $d)
