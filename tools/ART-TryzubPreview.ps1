# ART-TryzubPreview.ps1 - render the tryzub at a list of glyph heights on the
# actual tile colours, upscaled x8 so tiny sizes can be judged honestly.
param(
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\art-star\tryzub_preview.png',
  [string]$Sizes = '24,28,32,36,40,44,48,56',
  [string]$Field = '2A3644',
  [string]$InkHex = 'F2F2E8',
  [int]$Zoom = 8
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSCommandPath
if (-not ('Tryzub' -as [type])) { Add-Type -Path (Join-Path $here 'ART-StarLib.cs') -ReferencedAssemblies 'System.Drawing' }
$ZoomP = $Zoom
Add-Type -AssemblyName System.Drawing

function H2([string]$s) {
  $out = New-Object 'int[]' 3
  $out[0] = [Convert]::ToInt32($s.Substring(0,2),16)
  $out[1] = [Convert]::ToInt32($s.Substring(2,2),16)
  $out[2] = [Convert]::ToInt32($s.Substring(4,2),16)
  return ,$out
}
$fldRgb = H2 $Field
$inkRgb = H2 $InkHex
Write-Output ("field=({0},{1},{2}) ink=({3},{4},{5})" -f $fldRgb[0],$fldRgb[1],$fldRgb[2],$inkRgb[0],$inkRgb[1],$inkRgb[2])
$list = $Sizes -split ',' | ForEach-Object { [int]$_.Trim() }

$cell = 72; $pad = 10
$cols = $list.Count
$bw = $cols * $cell; $bh = $cell
$bmp = New-Object System.Drawing.Bitmap ($bw*$Zoom), ($bh*$Zoom)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,18,20,24))
$g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'

for ($i=0; $i -lt $cols; $i++) {
  $h = $list[$i]
  $ox = $i*$cell + $pad; $oy = $pad
  $w = $cell - 2*$pad; $hh = $cell - 2*$pad
  # tile field
  for ($y=0;$y -lt $hh;$y++){ for($x=0;$x -lt $w;$x++){
    $bmp.SetPixel(($ox+$x)*$Zoom, ($oy+$y)*$Zoom, [System.Drawing.Color]::FromArgb(255,$fldRgb[0],$fldRgb[1],$fldRgb[2])) } }
  $cov = [Tryzub]::Coverage($w, $hh, 0, 0, ($w/2.0), ($hh/2.0), $h, 4)
  $solid=0
  for ($y=0;$y -lt $hh;$y++){ for($x=0;$x -lt $w;$x++){
    $a = $cov[$y*$w+$x]
    if ($a -le 0.003) { continue }
    if ($a -gt 0.5) { $solid++ }
    $r = [int]($inkRgb[0]*$a + $fldRgb[0]*(1-$a))
    $gg= [int]($inkRgb[1]*$a + $fldRgb[1]*(1-$a))
    $b = [int]($inkRgb[2]*$a + $fldRgb[2]*(1-$a))
    for ($zy=0;$zy -lt $Zoom;$zy++){ for($zx=0;$zx -lt $Zoom;$zx++){
      $bmp.SetPixel(($ox+$x)*$Zoom+$zx, ($oy+$y)*$Zoom+$zy, [System.Drawing.Color]::FromArgb(255,$r,$gg,$b)) } }
  } }
  # label bar
  $dark = if ($solid -gt 0) { 1 } else { 0 }
  for ($y=0;$y -lt 3;$y++){ for($x=0;$x -lt $w;$x++){
    $c = if (($solid -ge 12*$h/28) -and ($solid -le 40*$h/28)) { [System.Drawing.Color]::FromArgb(255,60,200,90) } else { [System.Drawing.Color]::FromArgb(255,200,60,60) }
    for ($zy=0;$zy -lt $Zoom;$zy++){ for($zx=0;$zx -lt $Zoom;$zx++){
      $bmp.SetPixel(($ox+$x)*$Zoom+$zx, ($oy+$hh-3+$y)*$Zoom+$zy, $c) } } } }
  Write-Output ("h={0,3}  solid={1,4} px  ({2:P1} of {3}x{4} box)" -f $h,$solid,($solid/[double]($w*$hh)),$w,$hh)
}
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"wrote $Out  ($($bw*$Zoom) x $($bh*$Zoom), zoom x$Zoom)"


