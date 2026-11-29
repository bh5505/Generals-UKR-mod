$ErrorActionPreference='Stop'
$here='mod\work\review-ring\r6'
Add-Type -TypeDefinition ([IO.File]::ReadAllText((Join-Path $here 'R6Img.cs'))) -ReferencedAssemblies @('System','System.Core','System.Drawing') -Language CSharp
function Diff($p1,$p2){
  $a=[R6Img.Img]::Load((Resolve-Path $p1).Path)
  $b=[R6Img.Img]::Load((Resolve-Path $p2).Path)
  $n=$a.W*$a.H
  $sum=0.0; $big=0; $mx=0
  for($i=0;$i -lt $n;$i++){
    $ca=$a.A[$i]; $cb=$b.A[$i]
    $dd=[Math]::Abs((($ca -shr 16) -band 0xFF) - (($cb -shr 16) -band 0xFF)) + [Math]::Abs((($ca -shr 8) -band 0xFF) - (($cb -shr 8) -band 0xFF)) + [Math]::Abs(($ca -band 0xFF) - ($cb -band 0xFF))
    $dd=$dd/3.0
    $sum=$sum+$dd
    if($dd -gt 20){$big=$big+1}
    if($dd -gt $mx){$mx=$dd}
  }
  $o = New-Object PSObject
  $o | Add-Member -NotePropertyMembers @{ mean=($sum/$n); bigPct=(100.0*$big/$n); max=$mx }
  return $o
}
$r = Diff 'mod\work\review-ring\r6\render\A_T64_realCameo.tga' 'mod\work\review-ring\r6\render\B_T72_realCameo.tga'
Write-Host ("type=" + $r.GetType().FullName)
Write-Host ("mean {0:N2} big {1:N1} max {2:N0}" -f $r.mean,$r.bigPct,$r.max)
