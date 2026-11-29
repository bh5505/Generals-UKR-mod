# Pack-B07Renders.ps1
# Pack the B-07 offline W3D renders into the portrait sheet.
#
# WHY: the portrait sheet currently holds 4-cell duplicate groups (T72/TrophyTank/Abrams/T64 all
# show one tank; Saper/Strilets/Diversant/TrophyTeam all show one soldier) because Grok art was
# packed over a sheet whose cells had been derived from shared portraits.
#
# B-07's renderer draws each cell from the mod's OWN W3D model, so every identity is distinct by
# construction. tools\B07-RenderAll.ps1 regenerated all 37 just now (0 missed faces).
#
# Mapping: UkrPortrait_<X>  ->  render cell <X>_120.tga   (identical name, 1:1)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$cellDir = Join-Path $root 'mod\work\ui\render\cells'
$bkDir = Join-Path $root 'mod\work\art\backup-before-b07pack'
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

# ---- portrait cells from the mapped-image INI ----
$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs=@(); $cur=$null
for ($i=0;$i -lt $lines.Count;$i++){
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)'){$cur=@{Name=$matches[1];Tex='';L=0;T=0;R=0;B=0};continue}
  if($cur){
    if($lines[$i] -match '^\s*Texture\s*=\s*(\S+)'){$cur.Tex=$matches[1]}
    if($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)'){$cur.L=[int]$matches[1];$cur.T=[int]$matches[2];$cur.R=[int]$matches[3];$cur.B=[int]$matches[4]}
    if($lines[$i] -match '^\s*End\s*$'){$imgs+=$cur;$cur=$null}}}

$sheetPath = Join-Path $texDir 'ukr_ui_portraits.tga'
Copy-Item $sheetPath (Join-Path $bkDir 'ukr_ui_portraits.tga') -Force
$sheet = Read-Sheet $sheetPath

$placed = 0; $noRender = @()
foreach ($im in ($imgs | Where-Object { $_.Tex -eq 'ukr_ui_portraits.tga' })) {
  # UkrPortrait_Saper -> Saper_120.tga
  if ($im.Name -notmatch '^UkrPortrait_(.+)$') { continue }
  $id = $matches[1]
  $src = Join-Path $cellDir ($id + '_120.tga')
  if (-not (Test-Path $src)) { $noRender += $im.Name; continue }
  $cell = Read-Sheet $src
  $cw = $im.R - $im.L; $ch = $im.B - $im.T
  for ($y=0; $y -lt $ch; $y++) {
    for ($x=0; $x -lt $cw; $x++) {
      $sx = [Math]::Min($x, $cell.W-1); $sy = [Math]::Min($y, $cell.H-1)
      $sheet.Bmp.SetPixel($im.L+$x, $im.T+$y, $cell.Bmp.GetPixel($sx,$sy))
    }
  }
  $cell.Bmp.Dispose()
  $placed++
}
"portraits packed from B-07 renders: $placed"
if ($noRender.Count -gt 0) { "   no render for: " + ($noRender -join ', ') }
Write-Sheet $sheet $sheetPath
$sheet.Bmp.Dispose()
'DONE'
