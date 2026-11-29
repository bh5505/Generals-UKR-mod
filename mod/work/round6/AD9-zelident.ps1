# AD9-zelident.ps1 - decide WHICH portrait is in the ship tree: the real photograph rebuild,
# or the earlier AI likeness. Independent of any prior agent's claim.
#
# Method: the photo rebuild is a crop+grade of zelensky_source.jpg. So it must correlate
# strongly with the source photograph's luminance structure. The likeness was generated and
# must NOT correlate. Correlation is computed on a normalised 48x48 luminance downsample,
# which survives downscale/contrast changes but not a different face.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$root = 'C:\Users\libby\Default Project'

function LumaFromBitmap([System.Drawing.Bitmap]$bm, [int]$n) {
  # box-downsample to n x n luminance
  $out = New-Object 'double[]' ($n*$n)
  $bw = $bm.Width / [double]$n; $bh = $bm.Height / [double]$n
  for ($y=0; $y -lt $n; $y++) {
    for ($x=0; $x -lt $n; $x++) {
      $sum=0.0; $cnt=0.0
      $x0=[int]($x*$bw); $x1=[Math]::Min($bm.Width-1,[int](($x+1)*$bw)-1)
      $y0=[int]($y*$bh); $y1=[Math]::Min($bm.Height-1,[int](($y+1)*$bh)-1)
      for ($yy=$y0; $yy -le $y1; $yy++) {
        for ($xx=$x0; $xx -le $x1; $xx++) {
          $c = $bm.GetPixel($xx,$yy)
          $sum += 0.2126*$c.R + 0.7152*$c.G + 0.0722*$c.B
          $cnt++
        }
      }
      $out[$y*$n+$x] = if ($cnt -gt 0) { $sum/$cnt } else { 0 }
    }
  }
  return $out
}

function ReadTgaLuma([string]$p, [int]$n) {
  # art rect of a 256x256 canvas holding 192x192 art at 0,0 (AD8 layout) OR 48x48 native
  $b = [System.IO.File]::ReadAllBytes($p)
  $w  = [int]$b[12] -bor ([int]$b[13] -shl 8)
  $h  = [int]$b[14] -bor ([int]$b[15] -shl 8)
  $div = [int]([int]$b[16] / 8)
  $off = 18 + [int]$b[0]
  $artW = if ($w -eq 256) { 192 } elseif ($w -eq 64) { 48 } else { $w }
  $artH = if ($h -eq 256) { 192 } elseif ($h -eq 64) { 48 } else { $h }
  $out = New-Object 'double[]' ($n*$n)
  $bw = $artW / [double]$n; $bh = $artH / [double]$n
  for ($y=0; $y -lt $n; $y++) {
    for ($x=0; $x -lt $n; $x++) {
      $sum=0.0; $cnt=0.0
      $x0=[int]($x*$bw); $x1=[Math]::Min($artW-1,[int](($x+1)*$bw)-1)
      $y0=[int]($y*$bh); $y1=[Math]::Min($artH-1,[int](($y+1)*$bh)-1)
      for ($yy=$y0; $yy -le $y1; $yy++) {
        # TGA is bottom-up; art occupies top-left of the canvas => sample from the top
        $sy = $h - 1 - $yy
        $row = $off + $sy * $w * $div
        for ($xx=$x0; $xx -le $x1; $xx++) {
          $i = $row + $xx*$div
          $sum += 0.2126*$b[$i+2] + 0.7152*$b[$i+1] + 0.0722*$b[$i]
          $cnt++
        }
      }
      $out[$y*$n+$x] = if ($cnt -gt 0) { $sum/$cnt } else { 0 }
    }
  }
  return $out
}

function Corr($a,$b) {
  $n = $a.Length
  $ma=0.0;$mb=0.0
  for($i=0;$i -lt $n;$i++){ $ma+=$a[$i]; $mb+=$b[$i] }
  $ma/=$n; $mb/=$n
  $sa=0.0;$sb=0.0;$sab=0.0
  for($i=0;$i -lt $n;$i++){
    $da=$a[$i]-$ma; $db=$b[$i]-$mb
    $sa+=$da*$da; $sb+=$db*$db; $sab+=$da*$db
  }
  if ($sa -le 0 -or $sb -le 0) { return 0 }
  return $sab / [Math]::Sqrt($sa*$sb)
}

$N = 48
# source photo, square-cropped at top (CropBias 0) exactly as the tool does
$src = [System.Drawing.Bitmap]::FromFile((Join-Path $root 'mod\artwork\portraits\zelensky_source.jpg'))
$side = [Math]::Min($src.Width,$src.Height)
$rect = New-Object System.Drawing.Rectangle 0,0,$side,$side
$cropBm = $src.Clone($rect, $src.PixelFormat)
Write-Output "source photo: $($src.Width)x$($src.Height)  crop side=$side"
$photo = LumaFromBitmap $cropBm $N

$cands = @(
  @{ Label='SHIP  ZelenskyPortrait_192.tga'; Path=(Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_192.tga') },
  @{ Label='SHIP  ZelenskyPortrait_48.tga';  Path=(Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait_48.tga') },
  @{ Label='SHIP  ZelenskyPortrait.tga';     Path=(Join-Path $root 'mod\uk\Art\Textures\ZelenskyPortrait.tga') },
  @{ Label='LIKENESS backup _192';           Path=(Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_192.PRE-PHOTO.tga') },
  @{ Label='LIKENESS backup _48';            Path=(Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait_48.PRE-PHOTO.tga') },
  @{ Label='LIKENESS backup 48';             Path=(Join-Path $root 'mod\work\round6\backup-ZelenskyPortrait.PRE-PHOTO.tga') },
  @{ Label='CONTROL HromPortrait_192 (other person)'; Path=(Join-Path $root 'mod\uk\Art\Textures\HromPortrait_192.tga') },
  @{ Label='CONTROL MelnykPortrait_192 (other person)'; Path=(Join-Path $root 'mod\uk\Art\Textures\MelnykPortrait_192.tga') }
)

Write-Output ''
Write-Output "=== LUMINANCE CORRELATION WITH THE SOURCE PHOTOGRAPH (48x48 normalised) ==="
foreach ($c in $cands) {
  if (-not (Test-Path $c.Path)) { Write-Output ("  {0,-42} MISSING" -f $c.Label); continue }
  $l = ReadTgaLuma $c.Path $N
  $r = Corr $photo $l
  Write-Output ("  {0,-42} r = {1,6:N3}" -f $c.Label, $r)
}
Write-Output ''
Write-Output 'INTERPRETATION: the photograph rebuild must correlate strongly (r > 0.6) with the'
Write-Output 'source photo. An independent generated likeness cannot, and unrelated people must be low.'
$src.Dispose(); $cropBm.Dispose()
