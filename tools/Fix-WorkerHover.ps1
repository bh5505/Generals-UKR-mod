# Fix-WorkerHover.ps1
# UkrCB_Worker_E (normal) and UkrCB_Worker_H (hover) are the SAME image, so hovering the Worker
# button on the command bar gives no visual feedback at all. Seen at 5x in
# FOR REVIEW\worker-buttons.png.
#
# The disabled state (UkrCB_Worker_I) IS distinct, so the button has some state language - the
# hover state was simply never made. This brightens the plate and warms the glyph for _H while
# leaving the hat silhouette untouched, matching the convention the chevron cells now use.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-workerhover'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

function Read-Sheet([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8); $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $top = [bool]($b[17] -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $w + $x) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $a = if ($div -eq 4) { $b[$o+3] } else { 255 }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($a, $b[$o+2], $b[$o+1], $b[$o]))
    }
  }
  return @{ Bmp=$bmp; W=$w; H=$h; Bpp=$bpp }
}
function Write-Sheet($sheet, [string]$path) {
  $w=$sheet.W; $h=$sheet.H; $div=[int]($sheet.Bpp/8)
  $hdr = New-Object byte[] 18
  $hdr[2]=2
  $hdr[12]=$w -band 0xFF; $hdr[13]=($w -shr 8) -band 0xFF
  $hdr[14]=$h -band 0xFF; $hdr[15]=($h -shr 8) -band 0xFF
  $hdr[16]=$sheet.Bpp; $hdr[17]=0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y=0; $y -lt $h; $y++) { for ($x=0; $x -lt $w; $x++) {
    $c = $sheet.Bmp.GetPixel($x,$y)
    $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
    if ($div -eq 4) { $out.Add($c.A) }
  } }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

# ---- locate the two cells ----
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$sheetPath = Join-Path $texDir 'ukr_cb_small.tga'
Copy-Item $sheetPath (Join-Path $bkDir 'ukr_cb_small.tga') -Force
$sheet = Read-Sheet $sheetPath

$hover = $imgs | Where-Object { $_.Name -eq 'UkrCB_Worker_H' } | Select-Object -First 1
if (-not $hover) { throw 'UkrCB_Worker_H not found' }
$cw = $hover.R - $hover.L; $ch = $hover.B - $hover.T

# read the EXISTING normal cell pixels so the hat silhouette is preserved exactly
$normal = $imgs | Where-Object { $_.Name -eq 'UkrCB_Worker_E' } | Select-Object -First 1
$srcPx = @()
for ($y=0; $y -lt $ch; $y++) {
  $row = @()
  for ($x=0; $x -lt $cw; $x++) { $row += $sheet.Bmp.GetPixel($normal.L+$x, $normal.T+$y) }
  $srcPx += ,$row
}

# build the hover cell: brighten mid/dark tones, push the warm glyph up, add a top sheen
for ($y=0; $y -lt $ch; $y++) {
  for ($x=0; $x -lt $cw; $x++) {
    $c = $srcPx[$y][$x]
    # luminance decides whether this pixel is plate (dark) or glyph (bright/yellow)
    $lum = 0.299*$c.R + 0.587*$c.G + 0.114*$c.B
    if ($lum -lt 110) {
      # plate: lift it noticeably, cool
      $nr = [Math]::Min(255, [int]($c.R * 1.55) + 12)
      $ng = [Math]::Min(255, [int]($c.G * 1.55) + 14)
      $nb = [Math]::Min(255, [int]($c.B * 1.60) + 20)
    } else {
      # glyph (the hat): keep it warm, push slightly brighter
      $nr = [Math]::Min(255, [int]($c.R * 1.10) + 18)
      $ng = [Math]::Min(255, [int]($c.G * 1.10) + 14)
      $nb = [Math]::Min(255, [int]($c.B * 1.05))
    }
    # a soft top sheen so the hover reads as lit from above
    $sheen = [Math]::Max(0.0, (1.0 - ($y / [double]$ch)) * 22.0)
    $nr = [Math]::Min(255, [int]($nr + $sheen))
    $ng = [Math]::Min(255, [int]($ng + $sheen))
    $nb = [Math]::Min(255, [int]($nb + $sheen))
    $sheet.Bmp.SetPixel($hover.L+$x, $hover.T+$y, [System.Drawing.Color]::FromArgb(255,$nr,$ng,$nb))
  }
}
Write-Output 'rebuilt UkrCB_Worker_H as a distinct lit hover state'
Write-Sheet $sheet $sheetPath
$sheet.Bmp.Dispose()
'DONE'
