# downscale.ps1 - small overview of the capture so I can see the layout.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$ROOT='C:\Users\libby\Default Project'
$src=[System.Drawing.Bitmap]::FromFile((Join-Path $ROOT 'mod\work\qa\captures\round7\r7-24-inmatch-unit-select.png'))
$dw=[int]($src.Width/2); $dh=[int]($src.Height/2)
$dst=New-Object System.Drawing.Bitmap -ArgumentList $dw,$dh
$g=[System.Drawing.Graphics]::FromImage($dst)
$g.InterpolationMode=[System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.DrawImage($src,0,0,$dw,$dh); $g.Dispose(); $src.Dispose()
$out=Join-Path $ROOT 'mod\work\artdir\capture_half.png'
$dst.Save($out,[System.Drawing.Imaging.ImageFormat]::Png); $dst.Dispose()
"wrote $out $((Get-Item $out).Length) bytes ${dw}x${dh}"
