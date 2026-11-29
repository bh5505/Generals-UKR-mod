$ErrorActionPreference='Stop'
$here='mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
function Measure-ImgDiff($p1,$p2){
  $a=[R6Img.Img]::Load((Resolve-Path $p1).Path); $b=[R6Img.Img]::Load((Resolve-Path $p2).Path)
  $n=$a.W*$a.H; $sum=0.0; $big=0; $mx=0
  for($i=0;$i -lt $n;$i++){
    $ca=$a.A[$i]; $cb=$b.A[$i]
    $dd=[Math]::Abs((($ca -shr 16) -band 0xFF) - (($cb -shr 16) -band 0xFF)) + [Math]::Abs((($ca -shr 8) -band 0xFF) - (($cb -shr 8) -band 0xFF)) + [Math]::Abs(($ca -band 0xFF) - ($cb -band 0xFF))
    $dd=$dd/3.0; $sum=$sum+$dd
    if($dd -gt 20){$big=$big+1}
    if($dd -gt $mx){$mx=$dd}
  }
  $o=New-Object PSObject; $o|Add-Member -NotePropertyMembers @{mean=($sum/$n);bigPct=(100.0*$big/$n);max=$mx}; return $o
}
$pairs = New-Object System.Collections.ArrayList
[void]$pairs.Add(@{A='mod\work\round6\out\t64.png'; B='mod\work\round6\out\t72.png'; D='SHIPPED gen cameos: T-64 vs T-72 (same tank in game)'})
[void]$pairs.Add(@{A='mod\work\round6\out\abrams.png'; B='mod\work\round6\out\trophy.png'; D='SHIPPED gen: Abrams vs Trophy (different models)'})
[void]$pairs.Add(@{A='mod\work\round6\out\t64.png'; B='mod\work\round6\out\abrams.png'; D='SHIPPED gen: T-64 vs Abrams'})
foreach($p in $pairs){
  $d=Measure-ImgDiff $p.A $p.B
  Write-Host ("{0,-58} mean {1,6:N2}  >20: {2,5:N1}%  max {3,3:N0}" -f $p.D,$d.mean,$d.bigPct,$d.max)
}
