# Measure-Cells.ps1 - count distinct colours in every displayable MappedImage cell.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}
$cache=@{}; $flat=@(); $good=0; $rows=@()
foreach($im in $imgs){
  if(-not $cache.ContainsKey($im.Tex)){ $p=Join-Path $root ('mod\uk\Art\Textures\' + $im.Tex); if(-not(Test-Path $p)){continue}; $cache[$im.Tex]=[System.IO.File]::ReadAllBytes($p) }
  $b=$cache[$im.Tex]; $w=[int]$b[12]+([int]$b[13]-shl 8); $h=[int]$b[14]+([int]$b[15]-shl 8); $div=[int]($b[16]/8); $off=18
  if($div -lt 3){continue}
  $cw=$im.R-$im.L; $ch=$im.B-$im.T
  if($cw -le 0 -or $ch -le 0 -or $cw -gt 300 -or $ch -gt 300){continue}
  if($im.R -gt $w -or $im.B -gt $h){continue}
  $set=New-Object 'System.Collections.Generic.HashSet[int]'
  for($y=0;$y -lt $ch;$y++){for($x=0;$x -lt $cw;$x++){
    $o=$off+((($im.T+$y)*$w)+($im.L+$x))*$div
    if($o+2 -ge $b.Length){continue}
    [void]$set.Add(($b[$o]-shl 16)-bor($b[$o+1]-shl 8)-bor$b[$o+2])}}
  $rows += [pscustomobject]@{ Name=$im.Name; Tex=$im.Tex; Colours=$set.Count; W=$cw; H=$ch }
  if($set.Count -lt 40){ $flat += $im.Name } else { $good++ }
}
$rows | Export-Csv (Join-Path $root 'mod\work\art\cell-measure.csv') -NoTypeInformation
'cells with real tonal range (>=40): ' + $good
'still flat (<40): ' + $flat.Count
if ($flat.Count -gt 0) { $flat | ForEach-Object { '   ' + $_ } }
'sample of the fixed sheets:'
$rows | Where-Object { $_.Tex -match 'sci60|upg60' } | Select-Object -First 8 | ForEach-Object { '   {0,-28} {1,3} colours ({2}x{3})' -f $_.Name, $_.Colours, $_.W, $_.H }
