# bar_zoom.ps1 - the whole Command Bar strip at 3x so the layout is legible.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$src=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'))
$z=3
$x0=0;$y0=400;$cw=800;$ch=200
$dst=New-Object System.Drawing.Bitmap -ArgumentList ($cw*$z),($ch*$z)
$g=[System.Drawing.Graphics]::FromImage($dst)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
$g.PixelOffsetMode=[System.Drawing.Drawing2D.PixelOffsetMode]::Half
$g.DrawImage($src,(New-Object System.Drawing.Rectangle -ArgumentList 0,0,($cw*$z),($ch*$z)),
             (New-Object System.Drawing.Rectangle -ArgumentList $x0,$y0,$cw,$ch),
             [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose()
$p=Join-Path $ROOT 'mod\work\artdir\bar_full.png'
$dst.Save($p,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"wrote $p $((Get-Item $p).Length) bytes $($cw*$z)x$($ch*$z)"
