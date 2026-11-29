. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$b = [System.IO.File]::ReadAllBytes('C:\Users\libby\Default Project\mod\work\_rt.tga')
"len=$($b.Length)"
"b[18..21] = $($b[18]),$($b[19]),$($b[20]),$($b[21])"
"b[246..249] = $($b[246]),$($b[247]),$($b[248]),$($b[249])"
# manual assembly for file pixel 0
$tb = [int]$b[18]; $tg = [int]$b[19]; $tr = [int]$b[20]; $ta = [int]$b[21]
"manual: tb=$tb tg=$tg tr=$tr ta=$ta"
$v = ($ta -shl 24) -bor ($tr -shl 16) -bor ($tg -shl 8) -bor $tb
"manual value: 0x{0:X8}" -f $v
# now call the function on a 1x1 copy? simpler: read full and inspect px56 and px57
$r2 = ReadTga 'C:\Users\libby\Default Project\mod\work\_rt.tga'
"px56 = 0x{0:X8}  px57 = 0x{1:X8}" -f $r2.Px[56], $r2.Px[57]
# check if $ta is being clobbered: replicate the exact loop body
$w = 8; $h = 8; $off = 18; $bppDiv = 4; $hasA = $true
$fy = 0; $x = 0
$ty = $h - 1 - $fy
$o = $off + ($fy * $w + $x) * $bppDiv
$tb2 = $b[$o]; $tg2 = $b[$o + 1]; $tr2 = $b[$o + 2]
$ta2 = 255
if ($hasA) { $ta2 = $b[$o + 3] }
"replicate: o=$o tb=$tb2 tg=$tg2 tr=$tr2 ta=$ta2"
$v2 = ($ta2 -shl 24) -bor ($tr2 -shl 16) -bor ($tg2 -shl 8) -bor $tb2
"replicate value: 0x{0:X8}" -f $v2
"types: tb2=$($tb2.GetType().Name) ta2=$($ta2.GetType().Name)"
