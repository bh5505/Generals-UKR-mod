# FoldArt.ps1 - WIC-decode a PNG and write a game-conformant 32-bit TGA (bottom-up, desc 0x08),
# then verify by full byte roundtrip. One process converts the whole map (fast).
# Map file lines: <pngPath>\t<originalTextureNameWithoutExt>   (dest = ukr_<name>.tga in OutDir)
param(
  [Parameter(Mandatory=$true)][string]$Map,
  [Parameter(Mandatory=$true)][string]$OutDir
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationCore
. (Join-Path $PSScriptRoot 'DdsOps.ps1')

function WriteTgaFromBgra([string]$path, [int]$w, [int]$h, [byte[]]$buf) {
  $row = $w * 4
  $out = New-Object byte[] (18 + $row * $h)
  # header: idlen=0 cmaptype=0 coloridx=0 cmaplen=0 x=0 y=0
  $out[2] = 2
  $out[12] = [byte]($w -band 0xFF); $out[13] = [byte](($w -shr 8) -band 0xFF)
  $out[14] = [byte]($h -band 0xFF); $out[15] = [byte](($h -shr 8) -band 0xFF)
  $out[16] = 32
  $out[17] = 8
  for ($fy = 0; $fy -lt $h; $fy++) {
    $srcRow = ($h - 1 - $fy) * $row
    $dstRow = 18 + $fy * $row
    [Array]::Copy($buf, $srcRow, $out, $dstRow, $row)
  }
  [System.IO.File]::WriteAllBytes($path, $out)
  return $out
}

$bcOpt = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
$bcCreate = [System.Windows.Media.Imaging.BitmapCreateOptions]::DelayCreation
$fmt = [System.Windows.Media.PixelFormats]::Bgra32
$pal = $null

$ok = 0; $bad = 0
foreach ($l in (Get-Content $Map)) {
  if (-not $l -or $l.Trim() -eq '' -or $l -match '^\s*#') { continue }
  $parts = $l -split "`t"
  if ($parts.Count -lt 2) { continue }
  $png = $parts[0].Trim(); $tex = $parts[1].Trim()
  $dst = Join-Path $OutDir ('ukr_' + $tex.ToLower() + '.tga')
  try {
    $rawBytes = [System.IO.File]::ReadAllBytes($png)
    $ms = New-Object System.IO.MemoryStream
    $ms.Write($rawBytes, 0, $rawBytes.Length)
    $ms.Position = 0
    $dec = New-Object System.Windows.Media.Imaging.PngBitmapDecoder($ms, $bcCreate, $bcOpt)
    $frame = $dec.Frames[0]
    $w = $frame.PixelWidth; $h = $frame.PixelHeight
    $conv = New-Object System.Windows.Media.Imaging.FormatConvertedBitmap($frame, $fmt, $pal, 0)
    $conv.Freeze()
    $lineBytes = $w * 4
    $buf = New-Object byte[] ($lineBytes * $h)
    $conv.CopyPixels($buf, $lineBytes, 0)
    $out = WriteTgaFromBgra $dst $w $h $buf
    # full byte roundtrip verify
    $back = [System.IO.File]::ReadAllBytes($dst)
    $mismatch = 0
    if ($back.Length -ne $out.Length) { $mismatch = -1 } else {
      for ($i = 0; $i -lt $out.Length; $i++) {
        if ($back[$i] -cne $out[$i]) { $mismatch++; if ($mismatch -ge 3) { break } }
      }
    }
    $status = if ($mismatch -eq 0) { 'OK' } else { "MISMATCH($mismatch)" }
    if ($mismatch -eq 0) { $ok++ } else { $bad++ }
    '  {0,-24} -> {1,-28} {2,4}x{3,-4} {4,8} B  {5}' -f (Split-Path $png -Leaf), (Split-Path $dst -Leaf), $w, $h, $out.Length, $status
  } catch {
    $bad++
    '  FAILED {0}: {1}' -f (Split-Path $png -Leaf), $_.Exception.Message
  }
}
"FoldArt done: ok=$ok bad=$bad"
if ($bad -gt 0) { exit 1 }
