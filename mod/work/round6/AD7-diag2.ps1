# AD7-diag2.ps1 - locate EXACTLY where the bytes changed, and map that to coordinates.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$cur = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$bak = Join-Path $root 'mod\work\round6\sci\out\ukr_ui_sci60.BEFORE-CONTRACT-SCI.tga'

$a=[System.IO.File]::ReadAllBytes($bak)
$c=[System.IO.File]::ReadAllBytes($cur)
"backup {0:N0} B   current {1:N0} B" -f $a.Length,$c.Length
''
'--- HEADERS ---'
'{0,-8} {1,6} {2,6} {3,4} {4,6} {5,10}' -f 'file','w','h','bpp','desc','pixels'
$aw=[int]$a[12] -bor ([int]$a[13] -shl 8); $ah=[int]$a[14] -bor ([int]$a[15] -shl 8)
$cw=[int]$c[12] -bor ([int]$c[13] -shl 8); $ch=[int]$c[14] -bor ([int]$c[15] -shl 8)
'{0,-8} {1,6} {2,6} {3,4} {4,6:X2} {5,10}' -f 'backup',$aw,$ah,[int]$a[16],[int]$a[17],($a.Length-18)
'{0,-8} {1,6} {2,6} {3,4} {4,6:X2} {5,10}' -f 'current',$cw,$ch,[int]$c[16],[int]$c[17],($c.Length-18)
''
'--- header bytes 0..17 ---'
'  backup : ' + (($a[0..17] | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')
'  current: ' + (($c[0..17] | ForEach-Object { '{0:X2}' -f $_ }) -join ' ')
''
$W=$cw; $H=$ch; $wh=4
# bounding box of changed bytes, converted to pixel coords under TOP-DOWN
$minPx=999999; $maxPx=-1
$n=0
for($i=18;$i -lt $c.Length;$i++){
  if($a[$i] -ne $c[$i]){
    $n++
    $p=[int][Math]::Floor(($i-18)/$wh)
    if($p -lt $minPx){$minPx=$p}; if($p -gt $maxPx){$maxPx=$p}
  }
}
"changed bytes: {0:N0}" -f $n
"changed pixel-index range: {0} .. {1}" -f $minPx,$maxPx
$y0=[int][Math]::Floor($minPx/$W); $y1=[int][Math]::Floor($maxPx/$W)
$rowMin=$y0-1; if($rowMin -lt 0){$rowMin=0}
$rowMax=$y1+1; if($rowMax -ge $H){$rowMax=$H-1}
"if TOP-DOWN    : rows {0}..{1}  (declared rect for ukr_sci_fpv is 151..199)" -f $rowMin,$rowMax
"if BOTTOM-UP   : rows {0}..{1}" -f ($H-1-$rowMax),($H-1-$rowMin)
''
'--- changed rows histogram (top-down row index -> changed byte count) ---'
$hist=@{}
for($i=18;$i -lt $c.Length;$i++){
  if($a[$i] -ne $c[$i]){
    $p=[int][Math]::Floor(($i-18)/$wh)
    $ry=[int][Math]::Floor($p/$W)
    if($hist.ContainsKey($ry)){$hist[$ry]++}else{$hist[$ry]=1}
  }
}
$rows = $hist.Keys | Sort-Object
$first = $rows | Select-Object -First 1
$last  = $rows | Select-Object -Last 1
"  first changed row = $first   last changed row = $last   distinct rows = $($rows.Count)"
# group contiguous row ranges
$prev=-2; $start=-1
foreach($r in $rows){
  if($r -ne $prev+1){
    if($start -ge 0){ "    rows $start..$prev" }
    $start=$r
  }
  $prev=$r
}
if($start -ge 0){ "    rows $start..$prev" }
''
'--- also check columns on one changed row ---'
if($rows.Count -gt 0){
  $r0 = $rows | Select-Object -First 1
  $cols=@{}
  for($x=0;$x -lt $W;$x++){
    for($b4=0;$b4 -lt 4;$b4++){
      $i=18+(($r0*$W)+$x)*4+$b4
      if($a[$i] -ne $c[$i]){ if($cols.ContainsKey($x)){$cols[$x]++}else{$cols[$x]=1} }
    }
  }
  $ck = $cols.Keys | Sort-Object
  "  row $r0 changed columns: $($ck | Select-Object -First 1) .. $($ck | Select-Object -Last 1)  (count $($ck.Count))"
}
