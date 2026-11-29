$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
foreach($n in @('ukr_uvlitetank','ukr_uvscorpion_m','ukr_l1cage_std')){
  $p = Join-Path $root ('mod\uk\Art\Textures\' + $n + '.tga')
  $im = [R6Img.Img]::Load($p)
  $W=$im.W;$H=$im.H;$n2=$W*$H
  $dark = 0; $hist = New-Object int[] 8
  for($i=0;$i -lt $n2;$i++){ $l=$im.Lum($i); if($l -lt 20){$dark++}; $hist[[Math]::Min(7,[int]($l/32))]++ }
  Write-Host ("{0,-20} {1,3}x{2,-3} <20: {3,5:N1}%" -f $n,$W,$H,(100.0*$dark/$n2))
  $bars=''
  for($b=0;$b -lt 8;$b++){ $bars += ("[{0}-{1}] {2,6:N1}%  " -f ($b*32),(($b+1)*32-1),(100.0*$hist[$b]/$n2)) }
  Write-Host ("   " + $bars)
  # alpha stats
  $a0=0; $a255=0
  for($i=0;$i -lt $n2;$i++){ $a=($im.A[$i] -shr 24) -band 0xFF; if($a -lt 8){$a0++}; if($a -gt 247){$a255++} }
  Write-Host ("   alpha: <8 = {0:N1}%   >247 = {1:N1}%" -f (100.0*$a0/$n2),(100.0*$a255/$n2))
}
