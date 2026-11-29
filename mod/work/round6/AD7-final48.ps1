# AD7-final48.ps1 - (a) prove the 64-canvas 48-window has no dark band and is centred,
#                   (b) build a native 1:1 evidence montage of all six picker/dossier cells.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$tex = Join-Path $root 'mod\uk\Art\Textures'
$outDir = Join-Path $root 'mod\work\round6'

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
  return [pscustomobject]@{W=$w;H=$h;RGB=$rgb}
}
function Tgl($t,$x,$y){ $i=($y*$t.W+$x)*3; return 0.2126*$t.RGB[$i]+0.7152*$t.RGB[$i+1]+0.0722*$t.RGB[$i+2] }
function ToBmp($t){
  $bmp=New-Object System.Drawing.Bitmap($t.W,$t.H)
  for($y=0;$y -lt $t.H;$y++){ for($x=0;$x -lt $t.W;$x++){ $i=($y*$t.W+$x)*3
    $bmp.SetPixel($x,$y,[System.Drawing.Color]::FromArgb(255,$t.RGB[$i],$t.RGB[$i+1],$t.RGB[$i+2])) } }
  return $bmp
}

'=== 64x64 CANVAS: is the 48 window filled, and is the subject centred? ==='
foreach($n in @('ZelenskyPortrait_48','HromPortrait_48','MelnykPortrait_48')){
  $t = ReadTgaTop (Join-Path $tex ($n + '.tga'))
  # column and row means across the 48 window
  $cols=@(); $rows=@()
  for($x=0;$x -lt 48;$x++){ $s=0.0; for($y=0;$y -lt 48;$y++){ $s += (Tgl $t $x $y) }; $cols += ($s/48) }
  for($y=0;$y -lt 48;$y++){ $s=0.0; for($x=0;$x -lt 48;$x++){ $s += (Tgl $t $x $y) }; $rows += ($s/48) }
  $minCol=($cols|Measure-Object -Minimum).Minimum; $maxCol=($cols|Measure-Object -Maximum).Maximum
  $meanAll=($cols|Measure-Object -Average).Average
  # a band would be a run of columns near-black: count columns whose mean is < 25% of the window mean
  $darkCols=0; foreach($v in $cols){ if($v -lt (0.25*$meanAll)){ $darkCols++ } }
  $darkRows=0; foreach($v in $rows){ if($v -lt (0.25*$meanAll)){ $darkRows++ } }
  # content centroid by luminance-weighted mass above the window's own median
  $med = ($cols | Sort-Object)[23]
  $sx=0.0;$sy=0.0;$n2=0
  for($y=0;$y -lt 48;$y++){ for($x=0;$x -lt 48;$x++){ $v=Tgl $t $x $y; if($v -gt $med){ $sx+=$x; $sy+=$y; $n2++ } } }
  '{0,-24} meanL={1,6:N1} darkCols={2,2} darkRows={3,2} cyst=({4,5:N1},{5,5:N1}) centroid-off=({6,5:N1},{7,5:N1})' -f `
    $n, $meanAll, $darkCols, $darkRows, ($sx/$n2), ($sy/$n2), (($sx/$n2)-23.5), (($sy/$n2)-23.5)
  # pad integrity: cols/rows 48..63 must be edge-clamped copies of 47
  $padOk=$true
  for($x=48;$x -lt 64;$x++){ for($y=0;$y -lt 64;$y++){ if([Math]::Abs((Tgl $t $x $y)-(Tgl $t 47 $y)) -gt 0.001){ $padOk=$false } } }
  for($y=48;$y -lt 64;$y++){ for($x=0;$x -lt 64;$x++){ if([Math]::Abs((Tgl $t $x $y)-(Tgl $t $x 47)) -gt 0.001){ $padOk=$false } } }
  '   pad beyond the 48 window is edge-clamped: {0}' -f $padOk
}

''
'=== NATIVE 1:1 MONTAGE (no scaling anywhere) ==='
# row 1: 192x192 dossier cells - Zelenskyy / Hrom / Melnyk
# row 2: 48x48 picker cells     - the same three
$gap=8; $labelH=0
$w = (3*192) + (4*$gap)
$h = 192 + $gap + 48 + (3*$gap)
"montage {0}x{1}" -f $w,$h
$m = New-Object System.Drawing.Bitmap($w,$h)
$gfx=[System.Drawing.Graphics]::FromImage($m)
$gfx.Clear([System.Drawing.Color]::FromArgb(255,24,24,26))
$names192=@('ZelenskyPortrait_192','HromPortrait_192','MelnykPortrait_192')
$names48 =@('ZelenskyPortrait_48','HromPortrait_48','MelnykPortrait_48')
for($i=0;$i -lt 3;$i++){
  $b192 = ToBmp (ReadTgaTop (Join-Path $tex ($names192[$i] + '.tga')))
  $x = $gap + $i*(192+$gap)
  # blit only the 192 art window (canvas is 256)
  $rect = New-Object System.Drawing.Rectangle(0,0,192,192)
  $gfx.DrawImage($b192, (New-Object System.Drawing.Rectangle($x,$gap,192,192)), $rect, [System.Drawing.GraphicsUnit]::Pixel)
  $b192.Dispose()
}
$y48 = $gap + 192 + $gap
for($i=0;$i -lt 3;$i++){
  $b48 = ToBmp (ReadTgaTop (Join-Path $tex ($names48[$i] + '.tga')))
  $x = $gap + $i*(192+$gap)
  $rect = New-Object System.Drawing.Rectangle(0,0,48,48)
  $gfx.DrawImage($b48, (New-Object System.Drawing.Rectangle($x, $y48, 48, 48)), $rect, [System.Drawing.GraphicsUnit]::Pixel)
  $b48.Dispose()
}
$gfx.Dispose()
$mp = Join-Path $outDir 'MON4-ZEL-REBUILT-native.png'
$m.Save($mp, [System.Drawing.Imaging.ImageFormat]::Png)
$m.Dispose()
"wrote $mp  ($((Get-Item $mp).Length) B)"
'  order: Zelenskyy / Hrom / Melnyk. Top row 192 (dossier), bottom row 48 (picker), 1:1.'
