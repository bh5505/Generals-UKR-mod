# AD7-sheet.ps1 - census of ukr_ui_sci60.tga: which cells have real art, which are backdrop?
# Decides whether writing cells in place is safe (other agents own other cells of this sheet).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

function ReadTgaTop([string]$p) {
  $b=[System.IO.File]::ReadAllBytes($p)
  $w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
  $div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18
  if($b[0] -ne 0){$off += [int]$b[0]}
  $rgb=New-Object byte[] ($w*$h*3)
  for($y=0;$y -lt $h;$y++){ $sy= if($top){$y}else{$h-1-$y}
    $srow=$off+$sy*$w*$div; $drow=$y*$w*3
    for($x=0;$x -lt $w;$x++){ $i=$srow+$x*$div
      $rgb[$drow+$x*3]=$b[$i+2]; $rgb[$drow+$x*3+1]=$b[$i+1]; $rgb[$drow+$x*3+2]=$b[$i] } }
  return [pscustomobject]@{W=$w;H=$h;RGB=$rgb;Bytes=$b.Length}
}
$t = ReadTgaTop $sheet
'=== ukr_ui_sci60.tga ==='
'   {0}x{1}  {2:N0} B' -f $t.W, $t.H, $t.Bytes

function CellStat($tg,$Left,$TopP,$Right,$Bot){
  $set=New-Object 'System.Collections.Generic.HashSet[int]'
  $counts=@{}
  for($y=$TopP;$y -lt $Bot;$y++){ for($x=$Left;$x -lt $Right;$x++){
    $i=($y*$tg.W+$x)*3
    $k=($tg.RGB[$i] -shl 16) -bor ($tg.RGB[$i+1] -shl 8) -bor $tg.RGB[$i+2]
    [void]$set.Add($k)
    if($counts.ContainsKey($k)){$counts[$k]++}else{$counts[$k]=1} } }
  $tot=($Right-$Left)*($Bot-$TopP)
  $top=($counts.GetEnumerator()|Sort-Object Value -Descending|Select-Object -First 1)
  return @{ Cols=$set.Count; DomPct=[Math]::Round(100.0*$top.Value/$tot,1); DomKey=$top.Key }
}

# every cell the INI names in this sheet
$lines=[System.IO.File]::ReadAllLines($ini,[System.Text.Encoding]::UTF8)
$cur=$null; $cells=@()
for($i=0;$i -lt $lines.Count;$i++){
  if($lines[$i] -match '^\s*MappedImage\s+(\S+)'){ $cur=@{N=$matches[1];L=0;T=0;R=0;B=0;Tex=''} }
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){ $cur.Tex=$matches[1] }
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){ $cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4] }
    if($lines[$i] -match '^\s*End\s*$'){ if($cur.Tex -eq 'ukr_ui_sci60.tga'){ $cells+=[pscustomobject]$cur }; $cur=$null } } }

'   {0} MappedImage cells point at this sheet' -f $cells.Count
''
'The NINE assigned to me (CONTRACT-SCI):'
$mine = @('ukr_sci_fpv','ukr_sci_salvage','ukr_sci_fibre','ukr_sci_ammo','ukr_sci_armour','ukr_sci_counterbattery','ukr_sci_repair2','ukr_upg_mig','ukr_unit_recon')
''
'{0,-26} {1,-14} {2,6} {3,7}  {4}' -f 'cell','rect','colours','domPct','status'
foreach($c in $cells){
  $st = CellStat $t $c.L $c.T $c.R $c.B
  $tag = ''
  if($mine -contains $c.N){ $tag='<-- MINE' }
  $flag = ''
  if($st.Cols -le 6){ $flag = 'EMPTY' } elseif($st.DomPct -ge 88){ $flag='FLAT' } else { $flag='art' }
  '{0,-26} {1,-14} {2,6} {3,6}%  {4} {5}' -f $c.N, ("{0},{1}-{2},{3}" -f $c.L,$c.T,$c.R,$c.B), $st.Cols, $st.DomPct, $flag, $tag
}
''
'=== which of the mine are visually EMPTY (not merely duplicated)? ==='
foreach($n in $mine){
  $c = $cells | Where-Object { $_.N -eq $n } | Select-Object -First 1
  if(-not $c){ '  MISSING FROM INI: ' + $n; continue }
  $st = CellStat $t $c.L $c.T $c.R $c.B
  $verdict = 'HAS ART'
  if($st.Cols -le 12 -or $st.DomPct -ge 80){ $verdict = 'EMPTY/BACKDROP' }
  '  {0,-26} cols={1,4} dom={2,5}%  {3}' -f $n,$st.Cols,$st.DomPct,$verdict
}
$t.Dispose()

