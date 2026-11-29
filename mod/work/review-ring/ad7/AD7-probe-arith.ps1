$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
'--- FromArgb probe ---'
$c = [System.Drawing.Color]::FromArgb(255, 0, 87, 183)
"Color.FromArgb(255,0,87,183) -> A=$($c.A) R=$($c.R) G=$($c.G) B=$($c.B)"
$y = [System.Drawing.Color]::FromArgb(255, 255, 215, 0)
"Color.FromArgb(255,255,215,0) -> A=$($y.A) R=$($y.R) G=$($y.G) B=$($y.B)"

'--- SolidBrush probe ---'
$bmp = New-Object System.Drawing.Bitmap -ArgumentList 8, 8
$g = [System.Drawing.Graphics]::FromImage($bmp)
$br = New-Object System.Drawing.SolidBrush -ArgumentList $y
$g.Clear($y)
$g.Dispose()
$p = $bmp.GetPixel(4, 4)
"after Clear(yellow): R=$($p.R) G=$($p.G) B=$($p.B)"
$bmp.Dispose()

'--- [byte] shift probe (the documented PS 5.1 trap) ---'
$by = [byte]87
"byte 87 -shl 8 = $($by -shl 8)"
"int  87 -shl 8 = $([int]87 -shl 8)"
$packed = (255 -shl 24) -bor (0 -shl 16) -bor ($by -shl 8) -bor 183
"packed with byte shift = 0x{0:X8}" -f $packed
$packed2 = (255 -shl 24) -bor (0 -shl 16) -bor ([int]$by -shl 8) -bor 183
"packed with int  shift = 0x{0:X8}" -f $packed2

'--- GetPixel returns byte ---'
$c2 = $bmp.GetPixel(0, 0)
'GetPixel colour channel types when assigned from a real bitmap:'
$bmp2 = New-Object System.Drawing.Bitmap -ArgumentList 4, 4
$gg = [System.Drawing.Graphics]::FromImage($bmp2)
$gg.Clear([System.Drawing.Color]::FromArgb(255, 0, 87, 183))
$gg.Dispose()
$px = $bmp2.GetPixel(1, 1)
"G type = $($px.G.GetType().Name)   value = $($px.G)"
"px.G -shl 8 = $($px.G -shl 8)"
$bmp2.Dispose()
