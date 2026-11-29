# AD7-dup.ps1 - hash every 60x48 cell of ukr_ui_sci60.tga to find byte-identical duplicates.
# This is the check Check-PlaceholderArt structurally cannot do (it measures flatness, not identity).
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$b=[System.IO.File]::ReadAllBytes($sheet)
$w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
$div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18

# extract a cell as a canonical top-down RGB byte block, then MD5 it
function CellHash($Left,$TopP,$Right,$Bot){
  $cw=$Right-$Left; $ch=$Bot-$TopP
  $buf=New-Object byte[] ($cw*$ch*3)
  for($y=0;$y -lt $ch;$y++){
    $yy=$TopP+$y
    $sy= if($top){$yy}else{$h-1-$yy}
    for($x=0;$x -lt $cw;$x++){
      $i=$off+(($sy*$w)+($Left+$x))*$div
      $o=($y*$cw+$x)*3
      $buf[$o]=$b[$i+2]; $buf[$o+1]=$b[$i+1]; $buf[$o+2]=$b[$i]
    }
  }
  $md5=[System.Security.Cryptography.MD5]::Create()
  $hash=$md5.ComputeHash($buf)
  return ([System.BitConverter]::ToString($hash) -replace '-','')
}

$lines=[System.IO.File]::ReadAllLines($ini,[System.Text.Encoding]::UTF8)
$cur=$null; $cells=@()
for($i=0;$i -lt $lines.Count;$i++){
  if($lines[$i] -match '^\s*MappedImage\s+(\S+)'){ $cur=@{N=$matches[1];L=0;T=0;R=0;B=0;Tex=''} }
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){ $cur.Tex=$matches[1] }
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){ $cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4] }
    if($lines[$i] -match '^\s*End\s*$'){ if($cur.Tex -eq 'ukr_ui_sci60.tga'){ $cells+=[pscustomobject]$cur }; $cur=$null } } }

'=== CELL HASHES (byte-identical cells share a hash) ==='
$rows=@{}
foreach($c in $cells){
  $hh = CellHash $c.L $c.T $c.R $c.B
  '{0,-26} {1}  {2},{3}-{4},{5}' -f $c.N, $hh.Substring(0,12), $c.L,$c.T,$c.R,$c.B
  if(-not $rows.ContainsKey($hh)){ $rows[$hh]=@() }
  $rows[$hh] += $c.N
}
''
'=== DUPLICATE GROUPS WITHIN THE SHEET ==='
$g=0
foreach($k in $rows.Keys){
  if($rows[$k].Count -gt 1){ $g++
    '  group {0}: {1} cells  hash {2}' -f $g, $rows[$k].Count, $k.Substring(0,12)
    '    ' + ($rows[$k] -join ', ') }
}
if($g -eq 0){ '  none' }
''
'=== the nine CONTRACT-SCI cells, and what they collide with ==='
$mine=@('ukr_sci_fpv','ukr_sci_salvage','ukr_sci_fibre','ukr_sci_ammo','ukr_sci_armour','ukr_sci_counterbattery','ukr_sci_repair2','ukr_upg_mig','ukr_unit_recon')
foreach($n in $mine){
  $c = $cells | Where-Object { $_.N -eq $n } | Select-Object -First 1
  if(-not $c){ continue }
  $hh = CellHash $c.L $c.T $c.R $c.B
  $same = $rows[$hh] | Where-Object { $_ -ne $n }
  '  {0,-26} {1}  shared with: {2}' -f $n, $hh.Substring(0,12), $(if($same){ ($same -join ', ') } else { '-' })
}
