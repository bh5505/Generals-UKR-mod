# R04-Predict.ps1 - predict Check-DuplicateCameos on the hypothetical packed sheet, WITHOUT
# touching the shipped file. Simulates the pack, then runs the gate's exact criterion.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir  = 'mod\uk\Art\Textures',
  [string]$CellDir = 'mod\work\ui\render\r04final',
  [string]$Only    = '',
  [int]$MinColours = 12
)
$ErrorActionPreference = 'Stop'
function ReadTgaTop([string]$p){
  $b=[IO.File]::ReadAllBytes($p)
  $w=[int]$b[12]+256*[int]$b[13]; $h=[int]$b[14]+256*[int]$b[15]
  $d=[int]($b[16]/8); $top=[bool]($b[17] -band 0x20); $off=18
  if($b[1] -ne 0){$off += $b[0]*4}
  $px=New-Object 'int[]' ($w*$h)
  for($y=0;$y -lt $h;$y++){ $sy=$y; if(-not $top){$sy=$h-1-$y}
    for($x=0;$x -lt $w;$x++){ $o=$off+(($sy*$w)+$x)*$d
      $px[$y*$w+$x]=(255 -shl 24) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o] } }
  return @{W=$w;H=$h;Px=$px}
}
$rects=@{}; $cur=$null
foreach($line in [IO.File]::ReadLines($IniPath)){
  if($line -match '^\s*MappedImage\s+(\S+)'){ $cur=@{n=$Matches[1];tex='';l=0;t=0;r=0;b=0} }
  elseif($cur){
    if($line -match '^\s*Texture\s*=\s*(\S+)'){ $cur.tex=$Matches[1] }
    elseif($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){
      $cur.l=[int]$Matches[1];$cur.t=[int]$Matches[2];$cur.r=[int]$Matches[3];$cur.b=[int]$Matches[4] }
    elseif($line -match '^\s*End'){ $rects[$cur.n]=$cur; $cur=$null } }
}
$want=@()
if ($Only) { $want = @($Only -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ }) }
# mutable copies of each sheet we may edit
$sheets=@{}
function GetSheet([string]$t){
  if(-not $sheets.ContainsKey($t)){ $s=ReadTgaTop (Join-Path $TexDir $t); $sheets[$t]=$s }
  return $sheets[$t]
}
# apply the proposed cells into the in-memory sheets
$applied=0
foreach($n in $rects.Keys){
  if($want.Count -gt 0 -and -not ($want -contains $n)) { continue }
  $cf = Join-Path $CellDir ($n+'_60.tga')
  if(-not (Test-Path $cf)) { continue }
  $im=$rects[$n]
  if(($im.r-$im.l) -ne 60 -or ($im.b-$im.t) -ne 48) { continue }
  $s=GetSheet $im.tex
  $c=ReadTgaTop $cf
  for($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 60;$x++){
    $s.Px[($im.t+$y)*$s.W + ($im.l+$x)] = $c.Px[$y*60+$x] } }
  $applied++
}
Write-Host ('proposed cells applied to the in-memory sheet: ' + $applied)

# now run the gate's criterion
$rows=@(); $excluded=@()
foreach($n in $rects.Keys){
  $im=$rects[$n]
  if ($im.tex -notmatch '\.tga$') { continue }
  $cw=$im.r-$im.l; $ch=$im.b-$im.t
  if($cw -le 0 -or $ch -le 0 -or $cw -gt 300 -or $ch -gt 300){ continue }
  $s=GetSheet $im.tex
  if($im.r -gt $s.W -or $im.b -gt $s.H){ continue }
  $buf=New-Object byte[] ($cw*$ch*3); $set=New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $i=0
  for($y=0;$y -lt $ch;$y++){ for($x=0;$x -lt $cw;$x++){
    $v=$s.Px[($im.t+$y)*$s.W+($im.l+$x)]
    $buf[$i*3]=[byte]($v -band 0xFF); $buf[$i*3+1]=[byte](($v -shr 8) -band 0xFF); $buf[$i*3+2]=[byte](($v -shr 16) -band 0xFF)
    $k=$v -band 0xFFFFFF
    if($set.ContainsKey($k)){$set[$k]++}else{$set[$k]=1}
    $i++ } }
  if($set.Count -lt $MinColours){ $excluded += $n; continue }
  $h=([BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($buf)) -replace '-','')
  $rows += [pscustomobject]@{ name=$n; hash=$h }
}
$groups = @($rows | Group-Object hash | Where-Object { $_.Count -gt 1 } | Sort-Object Count -Descending)
$allowed = @(
  @('UkrSUScudLauncher','UkrSUInflatableHimars'),
  @('UkrSUScorpion','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUInflatableT72'),
  @('UkrSUMarauder','UkrSUScorpion')
)
function Allowed($a,$b){ foreach($p in $allowed){ if(($p[0] -eq $a -and $p[1] -eq $b) -or ($p[0] -eq $b -and $p[1] -eq $a)){ return $true } }; return $false }
$real=@()
foreach($g in $groups){
  $names=@($g.Group | ForEach-Object { $_.name })
  $all=$true
  for($i=0;$i -lt $names.Count;$i++){ for($j=$i+1;$j -lt $names.Count;$j++){ if(-not (Allowed $names[$i] $names[$j])){ $all=$false } } }
  if(-not $all){ $real += $g }
}
Write-Host ''
Write-Host ('in-scope cells checked : ' + $rows.Count)
Write-Host ('distinct images        : ' + (@($rows | Group-Object hash).Count))
Write-Host ('excluded (<' + $MinColours + ' colours)  : ' + $excluded.Count)
Write-Host ('DUPLICATE groups       : ' + $real.Count)
foreach($g in $real){
  '   {0}x : {1}' -f $g.Count, (($g.Group | ForEach-Object { $_.name }) -join ' = ')
}
if($real.Count -eq 0){ Write-Host 'PREDICTED RESULT: PASS' } else { Write-Host 'PREDICTED RESULT: FAIL' }
