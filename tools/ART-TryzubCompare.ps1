# ART-TryzubCompare.ps1 - render literal vs bold tryzub at true size, side by side.
param(
  [string]$Out = 'C:\Users\libby\Default Project\mod\work\art-star\tz_compare.png',
  [string]$Sizes = '13,16,19,22,26,32',
  [int]$Zoom = 10
)
$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $PSCommandPath
if (-not ('Tryzub' -as [type])) { Add-Type -Path (Join-Path $here 'ART-StarLib.cs') -ReferencedAssemblies 'System.Drawing' }
Add-Type -AssemblyName System.Drawing
$list = $Sizes -split ',' | ForEach-Object { [int]$_.Trim() }
$cellW = 46; $rowH = 34; $pad = 4
$rows = 2
$bw = $pad*3 + $list.Count*$cellW
$bh = $pad*3 + $rows*$rowH
$bmp = New-Object System.Drawing.Bitmap ($bw*$Zoom), ($bh*$Zoom)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(255,14,16,20))
$tileR=42; $tileG=54; $tileB=68
for ($r=0; $r -lt $rows; $r++) {
  $bold = ($r -eq 0)
  for ($i=0; $i -lt $list.Count; $i++) {
    $h = $list[$i]
    $ox = $pad + $i*$cellW; $oy = $pad + $r*$rowH + $pad
    $w = $cellW - 2*$pad; $hh = $rowH - 2*$pad
    for ($y=0;$y -lt $hh;$y++){ for($x=0;$x -lt $w;$x++){
      for($zy=0;$zy -lt $Zoom;$zy++){ for($zx=0;$zx -lt $Zoom;$zx++){
        $bmp.SetPixel(($ox+$x)*$Zoom+$zx,($oy+$y)*$Zoom+$zy,[System.Drawing.Color]::FromArgb(255,$tileR,$tileG,$tileB)) } } } }
    $cov = [Tryzub]::Coverage($w,$hh,0,0,($w/2.0),($hh/2.0),$h,4,$bold)
    $solid=0
    for ($y=0;$y -lt $hh;$y++){ for($x=0;$x -lt $w;$x++){
      $a=$cov[$y*$w+$x]; if($a -le 0.003){continue}; if($a -gt 0.5){$solid++}
      $rr=[int](242*$a+$tileR*(1-$a)); $gg=[int](242*$a+$tileG*(1-$a)); $bb=[int](232*$a+$tileB*(1-$a))
      for($zy=0;$zy -lt $Zoom;$zy++){ for($zx=0;$zx -lt $Zoom;$zx++){
        $bmp.SetPixel(($ox+$x)*$Zoom+$zx,($oy+$y)*$Zoom+$zy,[System.Drawing.Color]::FromArgb(255,$rr,$gg,$bb)) } } } }
    Write-Output ("row={0} h={1,2} solid={2}" -f $(if($bold){'bold '}else{'literal'}),$h,$solid)
  }
}
$g.Dispose(); $bmp.Save($Out,[System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()
"wrote $Out ($($bw*$Zoom)x$($bh*$Zoom))  rows: top=bold bottom=literal"
