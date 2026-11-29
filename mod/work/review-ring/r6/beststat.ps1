$ErrorActionPreference='Stop'
$root='C:\Users\libby\Default Project'
$here = Join-Path $root 'mod\work\review-ring\r6'
if (-not ('R6Img.Img' -as [type])) { Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp }
foreach($n in @('BEST_mip1','BEST_mip4','BEST_mip8')){
  $c = [R6Img.Img]::Load((Join-Path $here ('render\' + $n + '.tga')))
  $m = [R6Img.Img]::Load((Join-Path $here ('render\' + $n + '_m.tga')))
  $n2=0;$s=0.0;$s2=0.0;$mx=0.0
  for($i=0;$i -lt ($c.W*$c.H);$i++){ if(((($m.A[$i] -shr 16) -band 0xFF)) -ge 128){ $l=$c.Lum($i); $s+=$l;$s2+=$l*$l;$n2++; if($l -gt $mx){$mx=$l} } }
  $mean=$s/[Math]::Max(1,$n2); $v=$s2/[Math]::Max(1,$n2)-$mean*$mean; $sd=0.0; if($v -gt 0){$sd=[Math]::Sqrt($v)}
  Write-Host ("{0,-10} subjMean {1,6:N1}  sd {2,5:N1}  max {3,3:N0}  px {4}" -f $n,$mean,$sd,$mx,$n2)
}
