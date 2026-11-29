Add-Type -AssemblyName System.Drawing
$src = "C:\Users\libby\Default Project\mod\artwork\portraits\zelensky_source.jpg"
$img = [System.Drawing.Image]::FromFile($src)
"img = $($img.Width) x $($img.Height)"
$side = [Math]::Min($img.Width, $img.Height)
$sw = 192; $sh = 192
$out = New-Object System.Drawing.Bitmap($sw, $sh)
"out = $($out.Width) x $($out.Height)"
$g = [System.Drawing.Graphics]::FromImage($out)
$dst = New-Object System.Drawing.Rectangle(0, 0, $sw, $sh)
"dst = $($dst.X),$($dst.Y),$($dst.Width),$($dst.Height)"
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($img, $dst, 0, 0, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose(); $img.Dispose()
"after draw: $($out.Width) x $($out.Height)"
$c = $out.GetPixel(10,10)
"pixel ok: $($c.R),$($c.G),$($c.B)"
$out.Dispose()
