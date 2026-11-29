# R04-BeforeAfter.ps1 - side-by-side at NATIVE 60x48: shipped cell | proposed cell, for the
# cells R04 intends to replace. This is the decision artefact.
param(
  [string]$CellDir = 'mod\work\ui\render\r04final',
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$TexDir = 'mod\uk\Art\Textures',
  [string]$Names = '',
  [string]$Out = 'FOR REVIEW\r04-BEFORE-AFTER.png'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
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
if (-not $Names) {
  $Names = (@(Get-ChildItem (Join-Path $CellDir '*_60.tga') | Sort-Object Name | ForEach-Object { $_.BaseName -replace '_60$','' }) -join ',')
}
$list=@($Names -split ',' | Where-Object { $_ })
$sheets=@{}
$SCL=3
$cw=60*$SCL+10; $chh=48*$SCL+22
$bmp=New-Object System.Drawing.Bitmap -ArgumentList (($cw*2)+40), ($chh*$list.Count+34)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,22,24,28))
$f1=New-Object System.Drawing.Font -ArgumentList 'Consolas',9
$f2=New-Object System.Drawing.Font -ArgumentList 'Consolas',11
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,215,215,220))
$hd=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,255,205,80))
$g.DrawString('SHIPPED (current)', $f2, $hd, 6, 6)
$g.DrawString('PROPOSED (R04 render)', $f2, $hd, $cw+26, 6)
for($i=0;$i -lt $list.Count;$i++){
  $n=$list[$i]
  $cy=$i*$chh+26
  $g.DrawString($n, $f1, $br, 6, $cy)
  # shipped
  if($rects.ContainsKey($n)){
    $im=$rects[$n]
    if(-not $sheets.ContainsKey($im.tex)){ $sheets[$im.tex]=ReadTgaTop (Join-Path $TexDir $im.tex) }
    $s=$sheets[$im.tex]
    for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
      $v=$s.Px[($im.t+$y)*$s.W+($im.l+$x)]
      $col=[System.Drawing.Color]::FromArgb(255,($v -shr 16) -band 0xFF,($v -shr 8) -band 0xFF,$v -band 0xFF)
      for($yy=0;$yy -lt $SCL;$yy++){for($xx=0;$xx -lt $SCL;$xx++){ $bmp.SetPixel(6+$x*$SCL+$xx, $cy+13+$y*$SCL+$yy, $col) }} }}
  }
  # proposed
  $pf = Join-Path $CellDir ($n+'_60.tga')
  if(Test-Path $pf){
    $c=ReadTgaTop $pf
    for($y=0;$y -lt 48;$y++){for($x=0;$x -lt 60;$x++){
      $v=$c.Px[$y*60+$x]
      $col=[System.Drawing.Color]::FromArgb(255,($v -shr 16) -band 0xFF,($v -shr 8) -band 0xFF,$v -band 0xFF)
      for($yy=0;$yy -lt $SCL;$yy++){for($xx=0;$xx -lt $SCL;$xx++){ $bmp.SetPixel($cw+26+$x*$SCL+$xx, $cy+13+$y*$SCL+$yy, $col) }} }}
  } else {
    $g.DrawString('(no cell)', $f1, $br, $cw+26, $cy+20)
  }
}
$g.Dispose()
$d=Split-Path $Out -Parent
if($d -and -not (Test-Path $d)){ New-Item -ItemType Directory -Force -Path $d | Out-Null }
$bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $Out).Length/1024); $bmp.Dispose()
Write-Host ('before/after -> ' + $Out + ' (' + $kb + ' KB)')


