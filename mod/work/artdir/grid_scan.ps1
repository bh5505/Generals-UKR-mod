# grid_scan.ps1 - coarse mean-colour grid of the Command Bar strip so the logo box
# can be located numerically rather than guessed.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$f = Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'
$bmp=[System.Drawing.Bitmap]::FromFile($f)
$W=$bmp.Width; $H=$bmp.Height
$rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
$d=$bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::ReadOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
$stride=$d.Stride; $raw=New-Object byte[] ($stride*$H)
[System.Runtime.InteropServices.Marshal]::Copy($d.Scan0,$raw,0,$raw.Length); $bmp.UnlockBits($d)

function CellMean([int]$x0,[int]$y0,[int]$cw,[int]$ch){
  $sr=0;$sg=0;$sb=0;$n=0
  for($y=$y0;$y -lt [Math]::Min($y0+$ch,$H);$y++){
    $row=$y*$stride
    for($x=$x0;$x -lt [Math]::Min($x0+$cw,$W);$x++){
      $o=$row+$x*4; $sb+=[int]$raw[$o]; $sg+=[int]$raw[$o+1]; $sr+=[int]$raw[$o+2]; $n++
    }
  }
  if($n -eq 0){ return '     .    ' }
  return ("{0,3}/{1,3}/{2,3}" -f [int]($sr/$n),[int]($sg/$n),[int]($sb/$n))
}

"=== mean RGB grid, 20x20 cells, y=460..600, x=560..800 (command bar right) ==="
$ys = 460
while($ys -lt 600){ 
  $line = "y{0,3} " -f $ys
  $xs = 560
  while($xs -lt 800){ $line += (CellMean $xs $ys 20 20) + '  '; $xs += 20 }
  $line
  $ys += 20
}
