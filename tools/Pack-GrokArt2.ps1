# Pack-GrokArt2.ps1 - correct per-sheet packer.
# Key fix: process ONE sheet at a time, read ITS OWN dimensions, and validate every rect
# against that sheet before writing. Skips any image that is flat (<40 colours) or wrong size.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$stage = Join-Path $root 'mod\work\art\grok-hq-stage'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-before-grok'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

$measure = @{}
foreach ($r in (Import-Csv (Join-Path $stage '_measure.csv'))) { $measure[$r.Name] = $r }

$hc = Join-Path $root 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$lines = [System.IO.File]::ReadAllLines($hc, [System.Text.Encoding]::UTF8)
$imgs = @(); $cur = $null
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*MappedImage\s+(\S+)') { $cur = @{ Name = $matches[1]; Tex = ''; L=0;T=0;R=0;B=0 }; continue }
  if ($cur) {
    if ($lines[$i] -match '^\s*Texture\s*=\s*(\S+)') { $cur.Tex = $matches[1] }
    if ($lines[$i] -match '^\s*Coords\s*=\s*Left:(-?\d+)\s+Top:(-?\d+)\s+Right:(-?\d+)\s+Bottom:(-?\d+)') {
      $cur.L=[int]$matches[1]; $cur.T=[int]$matches[2]; $cur.R=[int]$matches[3]; $cur.B=[int]$matches[4]
    }
    if ($lines[$i] -match '^\s*End\s*$') { $imgs += $cur; $cur = $null }
  }
}

function Read-TgaSheet([string]$path) {
  $b = [System.IO.File]::ReadAllBytes($path)
  $w = [int]$b[12] + ([int]$b[13] -shl 8)
  $h = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $desc = [int]$b[17]
  $top = [bool]($desc -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)
  $bmp = New-Object System.Drawing.Bitmap $w, $h
  for ($y = 0; $y -lt $h; $y++) {
    $sy = if ($top) { $y } else { $h - 1 - $y }
    for ($x = 0; $x -lt $w; $x++) {
      $o = $off + ($sy * $w + $x) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $bmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $b[$o+2], $b[$o+1], $b[$o]))
    }
  }
  return @{ Bitmap = $bmp; W = $w; H = $h; Bpp = $bpp; Path = $path }
}

function Write-TgaSheet($bitmap, [string]$path, [int]$bpp) {
  $w = $bitmap.Width; $h = $bitmap.Height
  $div = [int]($bpp / 8)
  $hdr = New-Object byte[] 18
  $hdr[2] = 2
  $hdr[12] = $w -band 0xFF; $hdr[13] = ($w -shr 8) -band 0xFF
  $hdr[14] = $h -band 0xFF; $hdr[15] = ($h -shr 8) -band 0xFF
  $hdr[16] = $bpp
  $hdr[17] = 0x20
  $out = New-Object System.Collections.Generic.List[byte]
  foreach ($x in $hdr) { $out.Add($x) }
  for ($y = 0; $y -lt $h; $y++) {
    for ($x = 0; $x -lt $w; $x++) {
      $c = $bitmap.GetPixel($x, $y)
      $out.Add($c.B); $out.Add($c.G); $out.Add($c.R)
      if ($div -eq 4) { $out.Add($c.A) }
    }
  }
  [System.IO.File]::WriteAllBytes($path, $out.ToArray())
}

$report = @()
$sheetNames = $imgs | Where-Object { $_.Tex -match '\.tga$' } | ForEach-Object { $_.Tex } | Sort-Object -Unique
foreach ($texName in $sheetNames) {
  $texPath = Join-Path $texDir $texName
  if (-not (Test-Path $texPath)) { continue }
  $cells = $imgs | Where-Object { $_.Tex -eq $texName }

  $sh = Read-TgaSheet $texPath
  $placed = 0; $skipped = 0; $oof = 0
  $changed = $false

  foreach ($im in $cells) {
    $src = Join-Path $stage ($im.Name + '.png')
    if (-not (Test-Path $src)) { $skipped++; continue }
    $m = $measure[$im.Name]
    if (-not $m) { $skipped++; continue }
    if ([int]$m.Colours -lt 40) { $skipped++; continue }
    $cw = $im.R - $im.L; $ch = $im.B - $im.T
    if ([int]$m.W -ne $cw -or [int]$m.H -ne $ch) { $skipped++; continue }
    # validate against THIS sheet's real dimensions
    if ($im.L -lt 0 -or $im.T -lt 0 -or $im.R -gt $sh.W -or $im.B -gt $sh.H) { $oof++; continue }

    $gb = New-Object System.Drawing.Bitmap $cw, $ch
    $gr = [System.Drawing.Graphics]::FromImage($gb)
    $img = [System.Drawing.Image]::FromFile($src)
    $gr.DrawImage($img, 0, 0, $cw, $ch)
    $gr.Dispose(); $img.Dispose()
    for ($y = 0; $y -lt $ch; $y++) {
      for ($x = 0; $x -lt $cw; $x++) { $sh.Bitmap.SetPixel($im.L + $x, $im.T + $y, $gb.GetPixel($x, $y)) }
    }
    $gb.Dispose()
    $placed++; $changed = $true
  }

  if ($changed) {
    Copy-Item $texPath (Join-Path $bkDir $texName) -Force
    Write-TgaSheet $sh.Bitmap $texPath $sh.Bpp
  }
  $sh.Bitmap.Dispose()
  $report += [pscustomobject]@{ Sheet = $texName; Dims = "$($sh.W)x$($sh.H)"; Cells = $cells.Count; Placed = $placed; Flat = $skipped; OOR = $oof }
  '   {0,-26} {1,-10} placed {2,3}/{3,3}  flat {4}  out-of-range {5}' -f $texName, "$($sh.W)x$($sh.H)", $placed, $cells.Count, $skipped, $oof
}
$report | Export-Csv (Join-Path $root 'mod\work\art\grok-pack2.csv') -NoTypeInformation
''
'   TOTAL cells replaced: ' + (($report | Measure-Object -Property Placed -Sum).Sum)
