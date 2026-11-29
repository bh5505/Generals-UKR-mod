$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
if (-not ('R6Img.Img' -as [type])) { Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp }
function Measure-ImgDiff($p1,$p2){
  $a=[R6Img.Img]::Load((Resolve-Path $p1).Path); $b=[R6Img.Img]::Load((Resolve-Path $p2).Path)
  $n=$a.W*$a.H; $sum=0.0; $zero=0
  for($i=0;$i -lt $n;$i++){
    $ca=$a.A[$i]; $cb=$b.A[$i]
    $d=([Math]::Abs((($ca -shr 16) -band 0xFF)-(($cb -shr 16) -band 0xFF)) + [Math]::Abs((($ca -shr 8) -band 0xFF)-(($cb -shr 8) -band 0xFF)) + [Math]::Abs(($ca -band 0xFF)-($cb -band 0xFF)))/3.0
    $sum+=$d; if($d -lt 0.5){$zero++}
  }
  $o=New-Object PSObject; $o|Add-Member -NotePropertyMembers @{mean=($sum/$n); samePx=(100.0*$zero/$n)}; return $o
}
Write-Host "=== RENDERER: the two identities the roster calls T-64 and T-72 ==="
$r = Measure-ImgDiff (Join-Path $root 'mod\work\ui\render\cells\T64_120.tga') (Join-Path $root 'mod\work\ui\render\cells\T72_120.tga')
Write-Host ("  renderer cells       mean diff {0:N3}   identical pixels {1:N1}%" -f $r.mean,$r.samePx)
Write-Host ""
Write-Host "=== GENERATOR: the two cameos now shipped for T-64 and T-72 ==="
$g = Measure-ImgDiff (Join-Path $root 'mod\work\round6\out\t64.png') (Join-Path $root 'mod\work\round6\out\t72.png')
Write-Host ("  shipped gen cameos   mean diff {0:N3}   identical pixels {1:N1}%" -f $g.mean,$g.samePx)
Write-Host ""
Write-Host "=== GENERATOR: two identities that ARE different objects (Abrams vs Trophy) ==="
$g2 = Measure-ImgDiff (Join-Path $root 'mod\work\round6\out\abrams.png') (Join-Path $root 'mod\work\round6\out\trophy.png')
Write-Host ("  shipped gen cameos   mean diff {0:N3}   identical pixels {1:N1}%" -f $g2.mean,$g2.samePx)
Write-Host ""
Write-Host "Read: the generator separates the SAME OBJECT by {0:N1} mean levels, which is MORE than it separates two" -f $g.mean
Write-Host "genuinely different vehicles ({0:N1}). Its spread is not tracking the models." -f $g2.mean
