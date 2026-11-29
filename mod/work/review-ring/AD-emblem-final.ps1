# AD-emblem-final.ps1 -- build UkrFactionEmblem 48x48 from the ARTIST'S canonical tryzub
# roundel (mod\artwork\emblems\roundel_256.png), decoded with WIC (never GDI+ for art PNGs).
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
. "$PSScriptRoot\..\..\..\tools\DdsOps.ps1"

$png = Join-Path $PSScriptRoot '..\..\artwork\emblems\roundel_256.png'
$png = (Resolve-Path $png).Path
$dst = 48

# --- WIC decode to BGRA32 (skill: GDI+ silently misdecodes colour-type-6 PNGs) ---
$dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder(
  (New-Object System.Uri($png)),
  [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,
  [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
$frame = $dec.Frames[0]
$conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap
$conv.BeginInit()
$conv.Source = $frame
$conv.DestinationFormat = [System.Windows.Media.PixelFormats]::Bgra32
$conv.EndInit()
$sw = $conv.PixelWidth; $sh = $conv.PixelHeight
$stride = $sw * 4
$buf = New-Object byte[] ($stride * $sh)
$conv.CopyPixels($buf, $stride, 0)
"WIC decoded ${sw}x${sh} BGRA32"

# --- box-average downscale 256 -> 48 (non-integer: use fractional boxes) ---
$out = New-Object 'int[]' ($dst * $dst)
$sx = [double]$sw / $dst
$sy = [double]$sh / $dst
$aZero = 0
for ($dy = 0; $dy -lt $dst; $dy++) {
  for ($dx = 0; $dx -lt $dst; $dx++) {
    $x0 = [int][Math]::Floor($dx * $sx); $x1 = [int][Math]::Floor(($dx + 1) * $sx)
    $y0 = [int][Math]::Floor($dy * $sy); $y1 = [int][Math]::Floor(($dy + 1) * $sy)
    if ($x1 -le $x0) { $x1 = $x0 + 1 }
    if ($y1 -le $y0) { $y1 = $y0 + 1 }
    $sr = 0.0; $sg = 0.0; $sb = 0.0; $sa = 0.0; $n = 0
    for ($y = $y0; $y -lt $y1; $y++) {
      $rb = $y * $stride
      for ($x = $x0; $x -lt $x1; $x++) {
        $o = $rb + $x * 4
        $sb += $buf[$o]; $sg += $buf[$o + 1]; $sr += $buf[$o + 2]; $sa += $buf[$o + 3]; $n++
      }
    }
    $ar = [int][Math]::Round($sr / $n); $ag = [int][Math]::Round($sg / $n); $ab = [int][Math]::Round($sb / $n)
    $aa = [int][Math]::Round($sa / $n)
    if ($aa -eq 0) { $aZero++ }
    $out[$dy * $dst + $dx] = ($aa -shl 24) -bor ($ar -shl 16) -bor ($ag -shl 8) -bor $ab
  }
}

$tga = Join-Path $PSScriptRoot 'ukr_faction_emblem.tga'
WriteTga32 $tga $dst $dst $out
"WROTE $tga  ($([int]((Get-Item $tga).Length)) bytes)"

# --- measure ---
$cols = New-Object 'System.Collections.Generic.HashSet[int]'
$gold = 0; $blue = 0; $aSum = 0
for ($i = 0; $i -lt $out.Length; $i++) {
  $v = $out[$i]; $null = $cols.Add($v)
  $a = ($v -shr 24) -band 0xFF; $aSum += $a
  $b = $v -band 0xFF; $g = ($v -shr 8) -band 0xFF; $r = ($v -shr 16) -band 0xFF
  if (($r -gt 150) -and ($g -gt 115) -and ($b -lt 110) -and ($r -gt ($b + 70))) { $gold++ }
  elseif (($b -gt 70) -and ($b -gt ($r + 25))) { $blue++ }
}
$tot = $out.Length
"48x48: colours=$($cols.Count)  alphaZero=$aZero  alphaMean=$([math]::Round($aSum/$tot,1))"
"  gold=$([math]::Round(100*$gold/$tot,1))%  blue=$([math]::Round(100*$blue/$tot,1))%"
if ($aZero -eq $tot) { throw "ALL-ALPHA-ZERO (DESIGN-LAW L5) - would render invisible" }

# edge energy
$es = 0.0; $ec = 0
for ($y = 1; $y -lt ($dst - 1); $y++) {
  for ($x = 1; $x -lt ($dst - 1); $x++) {
    $l = @()
    foreach ($oy in -1, 0, 1) { foreach ($ox in -1, 0, 1) {
      $v = $out[($y + $oy) * $dst + ($x + $ox)]
      $l += ((($v -shr 16) -band 0xFF) * 0.3 + (($v -shr 8) -band 0xFF) * 0.59 + ($v -band 0xFF) * 0.11) } }
    $gx = ($l[0] + 2 * $l[3] + $l[6]) - ($l[2] + 2 * $l[5] + $l[8])
    $gy = ($l[0] + 2 * $l[1] + $l[2]) - ($l[6] + 2 * $l[7] + $l[8])
    $es += [Math]::Sqrt($gx * $gx + $gy * $gy); $ec++
  }
}
"  edge energy = $([math]::Round($es / $ec, 2))"

# --- png preview (composite over the control-bar dark) ---
Add-Type -AssemblyName System.Drawing
$bmp = New-Object System.Drawing.Bitmap($dst, $dst)
for ($y = 0; $y -lt $dst; $y++) {
  for ($x = 0; $x -lt $dst; $x++) {
    $v = $out[$y * $dst + $x]
    $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, ($v -shr 16) -band 0xFF, ($v -shr 8) -band 0xFF, $v -band 0xFF))
  }
}
$outPng = Join-Path $PSScriptRoot 'UkrFactionEmblem48-FINAL.png'
$bmp.Save($outPng, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
"WROTE $outPng"
