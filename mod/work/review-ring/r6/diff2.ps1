$ErrorActionPreference='Stop'
$here='mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
function Measure-ImgDiff($p1,$p2){
  $a=[R6Img.Img]::Load((Resolve-Path $p1).Path); $b=[R6Img.Img]::Load((Resolve-Path $p2).Path)
  $n=$a.W*$a.H; $sum=0.0; $big=0; $mx=0; $any=0
  for($i=0;$i -lt $n;$i++){
    $ca=$a.A[$i]; $cb=$b.A[$i]
    $dd=[Math]::Abs((($ca -shr 16) -band 0xFF) - (($cb -shr 16) -band 0xFF)) + [Math]::Abs((($ca -shr 8) -band 0xFF) - (($cb -shr 8) -band 0xFF)) + [Math]::Abs(($ca -band 0xFF) - ($cb -band 0xFF))
    $dd=$dd/3.0; $sum=$sum+$dd
    if($dd -gt 0.5){$any=$any+1}
    if($dd -gt 20){$big=$big+1}
    if($dd -gt $mx){$mx=$dd}
  }
  $o=New-Object PSObject; $o|Add-Member -NotePropertyMembers @{mean=($sum/$n);anyPx=$any;anyPct=(100.0*$any/$n);bigPct=(100.0*$big/$n);max=$mx}; return $o
}
$d=Measure-ImgDiff 'mod\work\review-ring\r6\render\A_T64_realCameo.tga' 'mod\work\review-ring\r6\render\B_T72_realCameo.tga'
Write-Host ("RACK HIDE  T64(rack shown) vs T72(rack hidden):  mean {0:N3}  differing>0.5: {1} px ({2:N2}%)  >20: {3:N2}%  max {4:N0}" -f $d.mean,$d.anyPx,$d.anyPct,$d.bigPct,$d.max)
