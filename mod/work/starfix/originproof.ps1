$ErrorActionPreference='Stop'
$ROOT='C:\Users\libby\Default Project'
$delivery = Join-Path $ROOT 'mod\work\art\grok-opt\UkrCB_Logo.png'

Add-Type -AssemblyName System.Drawing
$bmp=[System.Drawing.Bitmap]::FromFile($delivery)
$w=$bmp.Width;$h=$bmp.Height
$g=0
for($y=0;$y -lt $h;$y++){for($x=0;$x -lt $w;$x++){
  $c=$bmp.GetPixel($x,$y)
  if($c.A -ge 128 -and $c.R -gt 130 -and $c.G -gt 100 -and $c.B -lt 135 -and ($c.R-$c.B) -gt 60){ $g++ }
}}
Write-Output ("Grok delivery mod\work\art\grok-opt\UkrCB_Logo.png : {0}x{1}, gold px = {2}" -f $w,$h,$g)
Write-Output ("shipped (pre-fix) ukr_cb_logo.tga device gold px = 513")
Write-Output ("match: {0}" -f $(if($g -eq 513){'EXACT - the star was pasted verbatim from this delivery'}else{'differs'}))
$bmp.Dispose()
