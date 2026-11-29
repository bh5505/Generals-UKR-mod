# R04-Verify.ps1 - numeric proof for the R04 cameo cells:
#   1. per-cell hash table (no two cells may hash the same - the gate's own criterion)
#   2. per-cell colour count / dominant share (catches placeholder-grade art)
#   3. pairwise correlation at the 60x48 delivery size (catches "distinct but same-looking")
#   4. before/after comparison against the currently shipped cell for the same name
param(
  [string]$CellDir = 'mod\work\ui\render\r04final',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures',
  [string]$OutTsv = 'mod\work\ui\R04-verification.tsv'
)
$ErrorActionPreference = 'Stop'

function ReadTgaTop([string]$p) {
  $b = [IO.File]::ReadAllBytes($p)
  $w = [int]$b[12] + 256*[int]$b[13]
  $h = [int]$b[14] + 256*[int]$b[15]
  $d = [int]($b[16]/8)
  $top = [bool]($b[17] -band 0x20)
  $off = 18
  if ($b[1] -ne 0) { $off += $b[0]*4 }
  $px = New-Object 'int[]' ($w*$h)
  for ($y=0;$y -lt $h;$y++) {
    $sy = $y
    if (-not $top) { $sy = $h-1-$y }
    for ($x=0;$x -lt $w;$x++) {
      $o = $off + (($sy*$w)+$x)*$d
      $px[$y*$w+$x] = (255 -shl 24) -bor ([int]$b[$o+2] -shl 16) -bor ([int]$b[$o+1] -shl 8) -bor [int]$b[$o]
    }
  }
  return @{ W=$w; H=$h; Px=$px }
}

$rects=@{}; $cur=$null
foreach ($line in [IO.File]::ReadLines($IniPath)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cur=@{ n=$Matches[1]; tex=''; l=0;t=0;r=0;b=0 } }
  elseif ($cur) {
    if ($line -match '^\s*Texture\s*=\s*(\S+)') { $cur.tex=$Matches[1] }
    elseif ($line -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.l=[int]$Matches[1];$cur.t=[int]$Matches[2];$cur.r=[int]$Matches[3];$cur.b=[int]$Matches[4] }
    elseif ($line -match '^\s*End') { $rects[$cur.n]=$cur; $cur=$null }
  }
}

$rows=@(); $hashes=@{}
$sheets=@{}
foreach ($f in (Get-ChildItem (Join-Path $CellDir '*_60.tga') | Sort-Object Name)) {
  $name = $f.BaseName -replace '_60$',''
  $c = ReadTgaTop $f.FullName
  if ($c.W -ne 60 -or $c.H -ne 48) { throw ('bad cell size ' + $f.Name) }
  # hash exactly what Check-DuplicateCameos hashes: the cell's RGB bytes
  $buf = New-Object byte[] (60*48*3)
  $set = New-Object 'System.Collections.Generic.Dictionary[int,int]'
  $lum=New-Object 'double[]' (60*48)
  for ($i=0;$i -lt (60*48);$i++) {
    $v = $c.Px[$i]
    $buf[$i*3]   = [byte]($v -band 0xFF)
    $buf[$i*3+1] = [byte](($v -shr 8) -band 0xFF)
    $buf[$i*3+2] = [byte](($v -shr 16) -band 0xFF)
    $k = $v -band 0xFFFFFF
    if ($set.ContainsKey($k)) { $set[$k]++ } else { $set[$k]=1 }
    $lum[$i] = 0.299*(($v -shr 16) -band 0xFF) + 0.587*(($v -shr 8) -band 0xFF) + 0.114*($v -band 0xFF)
  }
  $hsh = ([BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($buf)) -replace '-','')
  $top=0; foreach ($k in $set.Keys) { if ($set[$k] -gt $top) { $top=$set[$k] } }
  $lumS=0.0; foreach ($l in $lum) { $lumS += $l }
  # before: the shipped cell for this name
  $beforeHash=''; $beforeCol=0
  if ($rects.ContainsKey($name)) {
    $im=$rects[$name]
    if (-not $sheets.ContainsKey($im.tex)) { $sheets[$im.tex]=ReadTgaTop (Join-Path $TexDir $im.tex) }
    $s=$sheets[$im.tex]
    $bw=$im.r-$im.l; $bh=$im.b-$im.t
    $pb = New-Object byte[] ($bw*$bh*3)
    $bset = New-Object 'System.Collections.Generic.Dictionary[int,int]'
    $idx=0
    for ($y=0;$y -lt $bh;$y++) { for ($x=0;$x -lt $bw;$x++) {
      $v = $s.Px[($im.t+$y)*$s.W + ($im.l+$x)]
      $pb[$idx*3]=[byte]($v -band 0xFF); $pb[$idx*3+1]=[byte](($v -shr 8) -band 0xFF); $pb[$idx*3+2]=[byte](($v -shr 16) -band 0xFF)
      $kk = $v -band 0xFFFFFF
      if ($bset.ContainsKey($kk)) { $bset[$kk]++ } else { $bset[$kk]=1 }
      $idx++ } }
    $beforeHash = ([BitConverter]::ToString([Security.Cryptography.MD5]::Create().ComputeHash($pb)) -replace '-','').Substring(0,12)
    $beforeCol = $bset.Count
  }
  if ($hashes.ContainsKey($hsh)) { Write-Host ('!! DUPLICATE HASH: ' + $name + ' == ' + $hashes[$hsh]) }
  else { $hashes[$hsh] = $name }
  $rows += [pscustomobject]@{ cell=$name; hash=$hsh.Substring(0,12); colours=$set.Count
    dom=[Math]::Round($top/(60*48),3); lum=[Math]::Round($lumS/(60*48),1)
    beforeHash=$beforeHash; beforeColours=$beforeCol
    changed=$(if ($beforeHash -and $beforeHash -ne $hsh.Substring(0,12)) { 'CHANGED' } else { 'same' }) }
}
Write-Host ''
Write-Host '=== R04 cell verification (native 60x48) ==='
'{0,-24} {1,-14} {2,4} {3,6} {4,6}  {5,-9} {6}' -f 'cell','hash','col','dom','lum','vs shipped','shippedCol'
foreach ($r in $rows) {
  '{0,-24} {1,-14} {2,4} {3,6:N3} {4,6:N1}  {5,-9} {6}' -f $r.cell,$r.hash,$r.colours,$r.dom,$r.lum,$r.changed,$r.beforeColours
}
Write-Host ''
Write-Host ('cells: {0}   distinct hashes: {1}' -f $rows.Count, $hashes.Count)

# pairwise correlation at delivery size (luminance, mean-centred)
$n=$rows.Count
$maxC=0.0; $maxP=''
for ($i=0;$i -lt $n;$i++) {
  for ($j=$i+1;$j -lt $n;$j++) {
    $a = ReadTgaTop (Join-Path $CellDir ($rows[$i].cell+'_60.tga'))
    $b = ReadTgaTop (Join-Path $CellDir ($rows[$j].cell+'_60.tga'))
    $la=New-Object 'double[]' (60*48); $lb=New-Object 'double[]' (60*48)
    for ($k=0;$k -lt (60*48);$k++){
      $va=$a.Px[$k]; $vb=$b.Px[$k]
      $la[$k]=0.299*(($va -shr 16) -band 0xFF)+0.587*(($va -shr 8) -band 0xFF)+0.114*($va -band 0xFF)
      $lb[$k]=0.299*(($vb -shr 16) -band 0xFF)+0.587*(($vb -shr 8) -band 0xFF)+0.114*($vb -band 0xFF) }
    $ma=0.0;$mb=0.0; foreach($v in $la){$ma+=$v}; $ma/=(60*48); foreach($v in $lb){$mb+=$v}; $mb/=(60*48)
    $num=0.0;$da=0.0;$db=0.0
    for ($k=0;$k -lt (60*48);$k++){ $x=$la[$k]-$ma; $y=$lb[$k]-$mb; $num+=$x*$y; $da+=$x*$x; $db+=$y*$y }
    $c=0.0; if ($da -gt 0 -and $db -gt 0) { $c = $num/[Math]::Sqrt($da*$db) }
    if ($c -gt $maxC) { $maxC=$c; $maxP=($rows[$i].cell + ' vs ' + $rows[$j].cell) }
  }
}
Write-Host ('max pairwise luminance correlation: {0:N3}  ({1})' -f $maxC, $maxP)
$rows | Export-Csv -Path $OutTsv -NoTypeInformation -Delimiter "`t"
Write-Host ('verification -> ' + $OutTsv)

