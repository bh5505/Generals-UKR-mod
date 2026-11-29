# A19-MatrixProbe.ps1 - isolate the ColorMatrix saturation behaviour under PS 5.1.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap(4, 1)
$bmp.SetPixel(0, 0, [System.Drawing.Color]::FromArgb(255, 200, 50, 30))   # saturated red
$bmp.SetPixel(1, 0, [System.Drawing.Color]::FromArgb(255, 128, 128, 128)) # grey
$desat = 0.7; $gain = 1.5
$gr = New-Object System.Drawing.Imaging.ColorMatrix
$gr.Matrix00 = $gain * (0.299 + 0.701 * $desat)
$gr.Matrix01 = $gain * (0.299 + 0.701 * $desat)
$gr.Matrix02 = $gain * (0.299 + 0.701 * $desat)
$gr.Matrix10 = $gain * (0.587 - 0.587 * $desat)
$gr.Matrix11 = $gain * (0.587 - 0.587 * $desat)
$gr.Matrix12 = $gain * (0.587 - 0.587 * $desat)
$gr.Matrix20 = $gain * (0.114 - 0.114 * $desat)
$gr.Matrix21 = $gain * (0.114 - 0.114 * $desat)
$gr.Matrix22 = $gain * (0.114 - 0.114 * $desat)
$gr.Matrix33 = 1.0; $gr.Matrix44 = 1.0
$ia = New-Object System.Drawing.Imaging.ImageAttributes
$ia.SetColorMatrix($gr)
$dst = New-Object System.Drawing.Bitmap(4, 1)
$g = [System.Drawing.Graphics]::FromImage($dst)
$g.DrawImage($bmp, (New-Object System.Drawing.Rectangle(0, 0, 4, 1)), 0, 0, 4, 1, [System.Drawing.GraphicsUnit]::Pixel, $ia)
$g.Dispose()
for ($x = 0; $x -lt 2; $x++) {
  $p = $bmp.GetPixel($x, 0); $q = $dst.GetPixel($x, 0)
  'src ({0},{1},{2}) -> dst ({3},{4},{5})' -f $p.R, $p.G, $p.B, $q.R, $q.G, $q.B
}
