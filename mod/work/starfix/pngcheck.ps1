$ErrorActionPreference = 'Stop'
$ROOT = 'C:\Users\libby\Default Project'
$p = Join-Path $ROOT 'mod\artwork\emblems\tryzub.png'

Write-Output "=== GDI+ decode ==="
Add-Type -AssemblyName System.Drawing
$b = [System.Drawing.Bitmap]::FromFile($p)
Write-Output ("size {0}x{1}  pixelformat={2}" -f $b.Width,$b.Height,$b.PixelFormat)
$amin=255;$amax=0;$azero=0;$sum=0;$n=0
for($y=0;$y -lt $b.Height;$y++){ for($x=0;$x -lt $b.Width;$x++){
  $a=$b.GetPixel($x,$y).A; $sum+=$a; $n++
  if($a -lt $amin){$amin=$a}; if($a -gt $amax){$amax=$a}; if($a -eq 0){$azero++} } }
Write-Output ("GDI+ alpha min=$amin max=$amax mean={0:N1} zeroPx=$azero / $n" -f ($sum/$n))
$b.Dispose()

Write-Output ""
Write-Output "=== WIC decode ==="
Add-Type -AssemblyName PresentationCore
$fs = [System.IO.File]::OpenRead($p)
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($fs,[System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$fr = $dec.Frames[0]
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap
$conv.BeginInit(); $conv.Source=$fr; $conv.DestinationFormat=[System.Windows.Media.PixelFormats]::Bgra32; $conv.EndInit()
$wc=$conv.PixelWidth; $wh=$conv.PixelHeight
$stride=$wc*4
$buf=New-Object 'byte[]' ($stride*$wh)
$conv.CopyPixels($buf,$stride,0)
$amin2=255;$amax2=0;$azero2=0;$sum2=0
for($i=0;$i -lt $buf.Length;$i+=4){ $a=$buf[$i+3]; $sum2+=$a
  if($a -lt $amin2){$amin2=$a}; if($a -gt $amax2){$amax2=$a}; if($a -eq 0){$azero2++} }
Write-Output ("WIC size {0}x{1} alpha min=$amin2 max=$amax2 mean={2:N1} zeroPx=$azero2" -f $wc,$wh,($sum2/($wc*$wh)))
$fs.Close()

Write-Output ""
Write-Output "=== PNG header (color type) ==="
$raw=[System.IO.File]::ReadAllBytes($p)
Write-Output ("bitDepth={0} colorType={1} (6=truecolor+alpha, 3=indexed)" -f $raw[24], $raw[25])
