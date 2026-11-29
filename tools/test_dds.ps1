. 'C:\Users\libby\Default Project\tools\DdsOps.ps1'
$i = ReadDds 'C:\Users\libby\Default Project\mod\work\txextract\Art\Textures\utwall3_d.dds'
"W=$($i.W) H=$($i.H) levels=$($i.Levels.Count)"
$p = $i.Levels[0]
$midY = [int]($i.H / 2); $midX = [int]($i.W / 2)
"topL=$($p[0]) topR=$($p[$i.W - 1]) mid=$($p[$midY * $i.W + $midX]) botL=$($p[($i.H - 1) * $i.W])"
$a0 = 0; $a255 = 0
foreach ($c in $p) { $a = ($c -shr 24) -band 0xFF; if ($a -eq 0) { $a0++ } elseif ($a -eq 255) { $a255++ } }
"alpha: 0=$a0 255=$a255 total=$($p.Count)"
$j = ReadDds 'C:\Users\libby\Default Project\mod\work\txextract\Art\Textures\utlilwall_d.dds'
"lilwall W=$($j.W) H=$($j.H) levels=$($j.Levels.Count) px0=$($j.Levels[0][0]) pxLast=$($j.Levels[0][($j.W * $j.H) - 1])"
$k = ReadDds 'C:\Users\libby\Default Project\mod\work\txextract\Art\Textures\gstlth.dds'
"gstlth W=$($k.W) H=$($k.H) px0=$($k.Levels[0][0])"
$g = ReadDds 'C:\Users\libby\Default Project\mod\work\txextract\Art\Textures\housecolor3.dds'
"housecolor3 W=$($g.W) H=$($g.H) row0=$($g.Levels[0][0]),$($g.Levels[0][1]),$($g.Levels[0][2]),$($g.Levels[0][3]) row1px0=$($g.Levels[0][$g.W])"
