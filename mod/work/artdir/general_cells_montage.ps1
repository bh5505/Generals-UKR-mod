# general_cells_montage.ps1 - the four General-button cells at 8x, side by side.
# Decodes the TGA by hand (GDI+ cannot open TGA).
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'

function TgaToBitmap([string]$p){
  $b=[IO.File]::ReadAllBytes($p)
  $W=([int]$b[12] -bor ([int]$b[13] -shl 8)); $H=([int]$b[14] -bor ([int]$b[15] -shl 8))
  $off=18+[int]$b[0]; $top=[bool]([int]$b[17] -band 0x20)
  $bmp=New-Object System.Drawing.Bitmap -ArgumentList $W,$H
  $rect=New-Object System.Drawing.Rectangle -ArgumentList 0,0,$W,$H
  $d=$bmp.LockBits($rect,[System.Drawing.Imaging.ImageLockMode]::WriteOnly,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
  $stride=$d.Stride
  $raw=New-Object byte[] ($stride*$H)
  for($y=0;$y -lt $H;$y++){
    $row = if($top){$y}else{$H-1-$y}
    for($x=0;$x -lt $W;$x++){
      $o=$off+($row*$W+$x)*4
      $d2=$y*$stride+$x*4
      $raw[$d2]  =[byte]$b[$o]      # B
      $raw[$d2+1]=[byte]$b[$o+1]    # G
      $raw[$d2+2]=[byte]$b[$o+2]    # R
      $raw[$d2+3]=[byte]255
    }
  }
  [System.Runtime.InteropServices.Marshal]::Copy($raw,0,$d.Scan0,$raw.Length)
  $bmp.UnlockBits($d)
  return $bmp
}

$src=TgaToBitmap (Join-Path $ROOT 'mod\uk\Art\Textures\ukr_cb_small.tga')
$cells=@(
  @{N='enable';X=137;Y=65}, @{N='hot';X=205;Y=65},
  @{N='pushed';X=273;Y=65}, @{N='disabled';X=341;Y=65}
)
$cw=66;$ch=30;$z=8;$gap=6
$W=($cw*$z+$gap)*4-$gap; $H=$ch*$z
$dst=New-Object System.Drawing.Bitmap -ArgumentList $W,$H
$g=[System.Drawing.Graphics]::FromImage($dst)
$g.Clear([System.Drawing.Color]::FromArgb(255,255,0,255))
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$i=0
foreach($c in $cells){
  $dx=$i*($cw*$z+$gap)
  $g.DrawImage($src,(New-Object System.Drawing.Rectangle -ArgumentList $dx,0,($cw*$z),($ch*$z)),
               (New-Object System.Drawing.Rectangle -ArgumentList $c.X,$c.Y,$cw,$ch),
               [System.Drawing.GraphicsUnit]::Pixel)
  $i++
}
$g.Dispose();$src.Dispose()
$p=Join-Path $ROOT 'mod\work\artdir\general_cells.png'
$dst.Save($p,[System.Drawing.Imaging.ImageFormat]::Png);$dst.Dispose()
"wrote $p $((Get-Item $p).Length) bytes ${W}x${H}  order: enable|hot|pushed|disabled"
