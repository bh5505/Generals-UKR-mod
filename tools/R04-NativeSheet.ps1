# R04-NativeSheet.ps1 - the honest readability test: build the contact sheet AT NATIVE 60x48.
# No zoom. If a cell does not read as its subject here, it will not read on the control bar.
param(
  [string]$CellDir = 'mod\work\ui\render\r04final',
  [string]$Out = 'FOR REVIEW\r04-NATIVE-60x48.png',
  [int]$Cols = 4,
  [string]$Title = 'R04 at NATIVE 60x48 (this is the delivered size)'
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$files = @(Get-ChildItem (Join-Path $CellDir '*_60.tga') | Sort-Object Name)
function ReadTgaTop([string]$p) {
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
$cw=60+8; $chh=48+18
$rows=[int][Math]::Ceiling($files.Count/$Cols)
$bmp=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$Cols+12), ($chh*$rows+30)
$g=[System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,30,32,36))
$f1=New-Object System.Drawing.Font -ArgumentList 'Consolas',9
$f2=New-Object System.Drawing.Font -ArgumentList 'Consolas',11
$br=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,215,215,220))
$hd=New-Object System.Drawing.SolidBrush -ArgumentList ([System.Drawing.Color]::FromArgb(255,255,205,80))
$g.DrawString($Title, $f2, $hd, 6, 6)
for($i=0;$i -lt $files.Count;$i++){
  $nm=$files[$i].BaseName -replace '_60$',''
  $cx=($i%$Cols)*$cw+6; $cy=[int]([Math]::Floor($i/$Cols))*$chh+26
  $g.DrawString($nm, $f1, $br, $cx, $cy)
  $c=ReadTgaTop $files[$i].FullName
  for($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 60;$x++){
    $v=$c.Px[$y*60+$x]
    $col=[System.Drawing.Color]::FromArgb(255,($v -shr 16) -band 0xFF,($v -shr 8) -band 0xFF,$v -band 0xFF)
    $bmp.SetPixel($cx+$x, $cy+13+$y, $col) } }
}
$g.Dispose()
$d=Split-Path $Out -Parent
if($d -and -not (Test-Path $d)){ New-Item -ItemType Directory -Force -Path $d | Out-Null }
$bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png)
$kb=[int]((Get-Item $Out).Length/1024); $bmp.Dispose()
Write-Host ('native sheet -> ' + $Out + ' (' + $kb + ' KB)')
