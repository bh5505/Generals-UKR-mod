# Pack-PartialDistinct.ps1
# 3 of the 10 duplicate groups are only PARTLY duplicated in the source art:
#
#   drones  : 4 names -> 3 distinct sources  (only Scout == GPS01 collide)
#   tanks   : 3 names -> 2 distinct sources  (only Marauder == InflatableT72 collide)
#   sci/upg : 9 names -> 5 distinct sources  (ap/armour/cbt/fibre/mig share one)
#
# For those, usable DIFFERENT art already exists and was simply flattened during packing.
# This re-packs each cell from its OWN source PNG, which recovers the distinctness that is
# already paid for. It cannot help the 7 groups that are one source image - those need drawings.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$stage = Join-Path $root 'mod\work\art\grok-final'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-partialdistinct'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

# names whose own source is DISTINCT but whose shipped cell is a copy of another
$targets = @(
  # drones: Scout and GPS01 collide; BattleDrone and SpGunship have their own art
  'UkrSABattleDrone','UkrSAScout','UkrSASpGunship','UkrSUGPS01',
  # tanks: Marauder and InflatableT72 collide; Scorpion has its own
  'UkrSUMarauder','UkrSUScorpion','UkrSUInflatableT72',
  # science/upgrade: ap/armour/cbt/fibre/mig collide among themselves, the other four are own
  'ukr_sci_repair2','ukr_upg_salvage','ukr_upg_ap','ukr_upg_armour','ukr_upg_cbt',
  'ukr_upg_fibre','ukr_upg_mig','ukr_unit_recon','ukr_unit_fpv'
)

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

# ---- mapped images ----
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$sheets = @{}
$placed = 0; $skipped = @()
foreach ($name in $targets) {
  $im = $imgs | Where-Object { $_.Name -eq $name } | Select-Object -First 1
  if (-not $im) { $skipped += "$name (no MappedImage)"; continue }
  $src = Join-Path $stage ($name + '.png')
  if (-not (Test-Path $src)) { $skipped += "$name (no source png)"; continue }
  if (-not $sheets.ContainsKey($im.Tex)) {
    $p = Join-Path $texDir $im.Tex
    Copy-Item $p (Join-Path $bkDir $im.Tex) -Force -ErrorAction SilentlyContinue
    $sheets[$im.Tex] = Read-Sheet $p
  }
  $sh = $sheets[$im.Tex]
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  if ($im.R -gt $sh.W -or $im.B -gt $sh.H) { $skipped += "$name (out of sheet)"; continue }
  $img = [System.Drawing.Image]::FromFile($src)
  $gb = New-Object System.Drawing.Bitmap $cw, $ch
  $gg = [System.Drawing.Graphics]::FromImage($gb)
  $gg.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
  $gg.DrawImage($img, (New-Object System.Drawing.Rectangle 0,0,$cw,$ch))
  $gg.Dispose(); $img.Dispose()
  for ($y=0; $y -lt $ch; $y++) { for ($x=0; $x -lt $cw; $x++) {
    $sh.Bmp.SetPixel($im.L+$x, $im.T+$y, $gb.GetPixel($x,$y)) } }
  $gb.Dispose()
  $placed++
}
"re-packed from their OWN distinct source: $placed cells"
if ($skipped.Count) { '   skipped: ' + ($skipped -join '; ') }
foreach ($t in $sheets.Keys) { Write-Sheet $sheets[$t] (Join-Path $texDir $t); "   wrote $t" }
foreach ($s in $sheets.Values) { $s.Bmp.Dispose() }
'DONE'
