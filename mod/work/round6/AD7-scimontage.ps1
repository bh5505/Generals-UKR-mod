# AD7-scimontage.ps1 - 2x montage of selected 60x48 cells so a human/agent can SEE them.
# Labelled rows, no scaling beyond a clean 2x nearest-neighbour.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$sheet = Join-Path $root 'mod\uk\Art\Textures\ukr_ui_sci60.tga'
$ini = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'

$b=[System.IO.File]::ReadAllBytes($sheet)
$w=[int]$b[12] -bor ([int]$b[13] -shl 8); $h=[int]$b[14] -bor ([int]$b[15] -shl 8)
$div=[int]([int]$b[16]/8); $top=[bool](([int]$b[17]) -band 0x20); $off=18

function CellBmp($Left,$TopP,$Right,$Bot){
  $cw=$Right-$Left; $ch=$Bot-$TopP
  $bmp=New-Object System.Drawing.Bitmap($cw,$ch)
  for($y=0;$y -lt $ch;$y++){
    $yy=$TopP+$y
    $sy= if($top){$yy}else{$h-1-$yy}
    for($x=0;$x -lt $cw;$x++){
      $i=$off+(($sy*$w)+($Left+$x))*$div
      $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$b[$i+2],$b[$i+1],$b[$i]))
    }
  }
  return $bmp
}

# pick the nine, in the order the brief listed them
$want = @('ukr_sci_fpv','ukr_sci_salvage','ukr_sci_fibre','ukr_sci_ammo','ukr_sci_armour','ukr_sci_counterbattery','ukr_sci_repair2','ukr_upg_mig','ukr_unit_recon')
# plus three cells that are certainly real art, for comparison
$ref  = @('ukr_sci_recon','ukr_sci_repair','ukr_sci_territorial')

$lines=[System.IO.File]::ReadAllLines($ini,[System.Text.Encoding]::UTF8)
$cur=$null; $cells=@{}
for($i=0;$i -lt $lines.Count;$i++){
  if($lines[$i] -match '^\s*MappedImage\s+(\S+)'){ $cur=@{N=$matches[1];L=0;T=0;R=0;B=0;Tex=''} }
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){ $cur.Tex=$matches[1] }
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){ $cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4] }
    if($lines[$i] -match '^\s*End\s*$'){ if($cur.Tex -eq 'ukr_ui_sci60.tga'){ $cells[$cur.N]=[pscustomobject]$cur }; $cur=$null } } }

$S=2                 # 2x
$cwd=60*$S; $chd=48*$S
$cols=6
$rows=[Math]::Ceiling(($want.Count+$ref.Count)/$cols)
$labH=14
$W=$cols*($cwd+6)+6
$H=$rows*($chd+$labH+6)+6
"montage ${W}x${H}"
$m=New-Object System.Drawing.Bitmap($W,$H)
$gfx=[System.Drawing.Graphics]::FromImage($m)
$gfx.Clear([System.Drawing.Color]::FromArgb(255,40,40,44))
$gfx.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$gfx.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$font=New-Object System.Drawing.Font('Consolas',7)
$brush=[System.Drawing.Brushes]::White
$all = @()
foreach($n in $want){ $all += ,@($n,'MINE') }
foreach($n in $ref){ $all += ,@($n,'ref') }
$k=0
for($r=0;$r -lt $rows;$r++){
  for($c=0;$c -lt $cols;$c++){
    if($k -ge $all.Count){ break }
    $n=$all[$k][0]; $kind=$all[$k][1]
    $cell=$cells[$n]
    if($cell){
      $cb=CellBmp $cell.L $cell.T $cell.R $cell.B
      $x=6+$c*($cwd+6); $y=6+$r*($chd+$labH+6)
      $rect=New-Object System.Drawing.Rectangle(0,0,$cb.Width,$cb.Height)
      $dst=New-Object System.Drawing.Rectangle($x,($y+$labH),$cwd,$chd)
      $gfx.DrawImage($cb,$dst,$rect,[System.Drawing.GraphicsUnit]::Pixel)
      $gfx.DrawRectangle([System.Drawing.Pens]::Gray,($x-1),($y+$labH-1),($cwd+1),($chd+1))
      $lbl = $n -replace '^ukr_',''
      $gfx.DrawString($lbl,$font,$brush,$x,($y+1))
      $cb.Dispose()
    }
    $k++
  }
}
$gfx.Dispose()
$mp=Join-Path $root 'mod\work\round6\MON5-SCI-CELLS-x2.png'
$m.Save($mp,[System.Drawing.Imaging.ImageFormat]::Png)
$m.Dispose()
"wrote $mp ($((Get-Item $mp).Length) B)"
'  first 9 = the CONTRACT-SCI cells; last 3 = cells known to hold real art (ref)'
