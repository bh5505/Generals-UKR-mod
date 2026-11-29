# Ingest-GrokArt.ps1 - extract + verify the Grok delivery, measure it, and report
# what will actually work. No writing into the ship tree yet.
$ErrorActionPreference = 'Stop'
$zip = 'C:\Users\libby\Downloads\UkraineMod_Icons_HQ.zip'
$stage = 'C:\Users\libby\Default Project\mod\work\art\grok-hq-stage'
New-Item -ItemType Directory -Path $stage -Force | Out-Null

Add-Type -AssemblyName System.IO.Compression.FileSystem
Add-Type -AssemblyName System.Drawing
[System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $stage)

$files = Get-ChildItem $stage -Filter '*.png'
"extracted: $($files.Count) PNG files"

# measure every image: dimensions, unique colours, alpha, mean luminance
$rows = @()
foreach ($f in $files) {
  try {
    $bmp = [System.Drawing.Bitmap]::FromFile($f.FullName)
    $cols = New-Object 'System.Collections.Generic.HashSet[int]'
    $lumSum = 0.0; $n = 0; $alphaMin = 255; $alphaMax = 0
    $stepX = [Math]::Max(1, [int]($bmp.Width / 60))
    $stepY = [Math]::Max(1, [int]($bmp.Height / 48))
    for ($y = 0; $y -lt $bmp.Height; $y += $stepY) {
      for ($x = 0; $x -lt $bmp.Width; $x += $stepX) {
        $c = $bmp.GetPixel($x, $y)
        [void]$cols.Add(($c.R -shl 16) -bor ($c.G -shl 8) -bor $c.B)
        $lumSum += (0.299 * $c.R + 0.587 * $c.G + 0.114 * $c.B)
        if ($c.A -lt $alphaMin) { $alphaMin = $c.A }
        if ($c.A -gt $alphaMax) { $alphaMax = $c.A }
        $n++
      }
    }
    $rows += [pscustomobject]@{
      Name = $f.BaseName; W = $bmp.Width; H = $bmp.Height
      Colours = $cols.Count
      Lum = [Math]::Round($lumSum / [Math]::Max(1, $n), 1)
      AlphaMin = $alphaMin; AlphaMax = $alphaMax
      KB = [Math]::Round($f.Length / 1024, 1)
    }
    $bmp.Dispose()
  } catch {
    $rows += [pscustomobject]@{ Name = $f.BaseName; W = 0; H = 0; Colours = 0; Lum = 0; AlphaMin = 0; AlphaMax = 0; KB = 0 }
  }
}

$rows | Export-Csv (Join-Path $stage '_measure.csv') -NoTypeInformation

"`n=== DIMENSION INVENTORY (what sizes did Grok actually produce?) ==="
$rows | Group-Object { "$($_.W)x$($_.H)" } | Sort-Object Count -Descending | ForEach-Object {
  '   {0,-12} {1,3} files' -f $_.Name, $_.Count
}

"`n=== TONAL DENSITY: Grok vs our old icons vs retail ==="
$iconRows = $rows | Where-Object { $_.W -le 200 -and $_.W -gt 0 }
$avg = ($iconRows | Measure-Object -Property Colours -Average).Average
'   Grok icons average unique colours : {0:N0}' -f $avg
'   our previous icons (60x48 cells)  : 78 - 100'
'   retail game cameos                : 145 - 241'

"`n=== ALPHA (opaque background required) ==="
$transparent = $rows | Where-Object { $_.AlphaMin -lt 200 -and $_.W -gt 0 }
'   files with transparency: ' + $transparent.Count + ' of ' + $rows.Count
$transparent | Select-Object -First 8 | ForEach-Object { '      ' + $_.Name + '  alphaMin=' + $_.AlphaMin }

"`n=== files that failed to load ==="
$bad = $rows | Where-Object { $_.W -eq 0 }
'   ' + $bad.Count
$bad | ForEach-Object { '      ' + $_.Name }

"`n=== the cells that matter most (build-bar cameos + portraits, 60x48 / 120x96) ==="
$rows | Where-Object { ($_.W -eq 60 -and $_.H -eq 48) -or ($_.W -eq 120 -and $_.H -eq 96) } | Select-Object -First 12 | ForEach-Object {
  '   {0,-30} {1,3}x{2,-3} cols={3,4} lum={4,5} {5}KB' -f $_.Name, $_.W, $_.H, $_.Colours, $_.Lum, $_.KB
}
