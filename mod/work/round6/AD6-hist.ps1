# AD6-hist.ps1 - histogram + subject isolation of the approved crop
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'
$src = Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'
$img = [System.Drawing.Image]::FromFile($src)
$side = [Math]::Min($img.Width, $img.Height)
$left = [int](($img.Width - $side) / 2)
$bmp = New-Object System.Drawing.Bitmap(192,192)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
$g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
$g.DrawImage($img, (New-Object System.Drawing.Rectangle(0,0,192,192)), $left, 0, $side, $side, [System.Drawing.GraphicsUnit]::Pixel)
$g.Dispose()

$hist = New-Object 'int[]' 256
$lumArr = [double[]]::new(36864)
for ($y=0;$y -lt 192;$y++){ for($x=0;$x -lt 192;$x++){
  $c=$bmp.GetPixel($x,$y)
  $lumVal = 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B
  $lumArr[$y*192+$x] = $lumVal
  $hist[[int][Math]::Min(255,[Math]::Round($lumVal))]++
}}
"luma percentiles (0-255):"
$cum = 0; $pc = @(0.01,0.05,0.10,0.25,0.50,0.75,0.90,0.95,0.99,0.995)
$targets = $pc | ForEach-Object { [int]($_ * 36864) }
$ti = 0
for ($i=0;$i -lt 256;$i++) {
  $cum += $hist[$i]
  while ($ti -lt $targets.Count -and $cum -ge $targets[$ti]) {
    "  p{0,-6} L={1}" -f ($pc[$ti]*100), $i
    $ti++
  }
}
"clip: p0.1%={0} p99.9%={1}   count@0={2} count@255={3}" -f 0,0,$hist[0],$hist[255]

# face/scene split: measure the 16px-block grid, and find which blocks are 'background'
""
"--- mean L per 12x12 block grid (16px blocks) ---"
for ($by=0;$by -lt 12;$by++) {
  $line=''
  for ($bx=0;$bx -lt 12;$bx++) {
    $s=0.0;$n=0
    for($y=$by*16;$y -lt ($by+1)*16;$y++){for($x=$bx*16;$x -lt ($bx+1)*16;$x++){$s += $lumArr[$y*192+$x];$n++}}
    $line += '{0,4:N0}' -f ($s/$n)
  }
  '{0,2} |{1}|' -f $by, $line
}
$bmp.Dispose(); $img.Dispose()


