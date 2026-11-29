# Pack-GrokArt.ps1 - write Grok's delivered PNGs into the existing sprite sheets at the
# exact coordinates the MappedImages already reference. Only files that are BOTH the right
# size AND tonally upgraded (>=40 colours) are used - anything else leaves the current art.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$stage = Join-Path $root 'mod\work\art\grok-hq-stage'
$texDir = Join-Path $root 'mod\uk\Art\Textures'
$bkDir = Join-Path $root 'mod\work\art\backup-before-grok'
New-Item -ItemType Directory -Path $bkDir -Force | Out-Null
Add-Type -AssemblyName System.Drawing

$measure = @{}
foreach ($r in (Import-Csv (Join-Path $stage '_measure.csv'))) { $measure[$r.Name] = $r }

# ---- parse every MappedImage: name -> (texture, rect) ----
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
"mapped images parsed: $($imgs.Count)"

# ---- which sheets do we touch? ----
$targets = $imgs | Where-Object { $_.Tex -match '\.tga$' } | Group-Object Tex
$summary = @()
foreach ($tg in $targets) {
  $texName = $tg.Group[0].Tex
  $texPath = Join-Path $texDir $texName
  if (-not (Test-Path $texPath)) { "   SKIP (no sheet): $texName"; continue }

  # load the sheet as a writable ARGB bitmap via our own TGA decode
  $b = [System.IO.File]::ReadAllBytes($texPath)
  $sw = [int]$b[12] + ([int]$b[13] -shl 8)
  $sh = [int]$b[14] + ([int]$b[15] -shl 8)
  $bpp = [int]$b[16]; $desc = [int]$b[17]
  $topOrigin = [bool]($desc -band 0x20)
  $off = 18; if ($b[1] -ne 0) { $off += $b[0] * 4 }
  $div = [int]($bpp / 8)

  $sheet = New-Object System.Drawing.Bitmap $sw, $sh
  for ($y = 0; $y -lt $sh; $y++) {
    $sy = if ($topOrigin) { $y } else { $sh - 1 - $y }
    for ($x = 0; $x -lt $sw; $x++) {
      $o = $off + ($sy * $sw + $x) * $div
      if ($o + 2 -ge $b.Length) { continue }
      $sheet.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(255, $b[$o+2], $b[$o+1], $b[$o]))
    }
  }

  $placed = 0; $skipped = 0
  foreach ($im in $tg.Group) {
    $src = Join-Path $stage ($im.Name + '.png')
    if (-not (Test-Path $src)) { $skipped++; continue }
    $m = $measure[$im.Name]
    if (-not $m) { $skipped++; continue }
    if ([int]$m.Colours -lt 40) { $skipped++; continue }          # flat - do not use
    $cw = $im.R - $im.L; $ch = $im.B - $im.T
    if ([int]$m.W -ne $cw -or [int]$m.H -ne $ch) { $skipped++; continue }   # size mismatch
    if ($im.L -lt 0 -or $im.T -lt 0 -or $im.R -gt $sw -or $im.B -gt $sh) { $skipped++; '   OUT-OF-RANGE rect: ' + $im.Name + ' ' + $im.L + ',' + $im.T + ',' + $im.R + ',' + $im.B; continue }

    $gb = New-Object System.Drawing.Bitmap $cw, $ch
    $g = [System.Drawing.Graphics]::FromImage($gb)
    $g.DrawImage([System.Drawing.Image]::FromFile($src), 0, 0, $cw, $ch)
    $g.Dispose()
    for ($y = 0; $y -lt $ch; $y++) {
      for ($x = 0; $x -lt $cw; $x++) {
        $sheet.SetPixel($im.L + $x, $im.T + $y, $gb.GetPixel($x, $y))
      }
    }
    $gb.Dispose()
    $placed++
  }

  Copy-Item $texPath (Join-Path $bkDir $texName) -Force
  # write back as 24-bit TGA (top-left origin), matching the game's expectation
  $outBytes = New-Object System.Collections.Generic.List[byte]
  $hdr = New-Object byte[] 18
  $hdr[2] = 2
  $hdr[12] = $sw -band 0xFF; $hdr[13] = ($sw -shr 8) -band 0xFF
  $hdr[14] = $sh -band 0xFF; $hdr[15] = ($sh -shr 8) -band 0xFF
  $hdr[16] = 24
  $hdr[17] = 0x20
  foreach ($hh in $hdr) { $outBytes.Add($hh) }
  for ($y = 0; $y -lt $sh; $y++) {
    for ($x = 0; $x -lt $sw; $x++) {
      $c = $sheet.GetPixel($x, $y)
      $outBytes.Add($c.B); $outBytes.Add($c.G); $outBytes.Add($c.R)
    }
  }
  $sheet.Dispose()
  [System.IO.File]::WriteAllBytes($texPath, $outBytes.ToArray())

  $summary += [pscustomobject]@{ Sheet = $texName; Placed = $placed; Skipped = $skipped; Cells = $tg.Count }
  "   {0,-28} placed {1,3} / {2,3}  (skipped {3})" -f $texName, $placed, $tg.Count, $skipped
}

$summary | Export-Csv (Join-Path $root 'mod\work\art\grok-pack-summary.csv') -NoTypeInformation
"`n=== totals ==="
'   cells replaced: ' + (($summary | Measure-Object -Property Placed -Sum).Sum)
'   cells left as-is: ' + (($summary | Measure-Object -Property Skipped -Sum).Sum)
