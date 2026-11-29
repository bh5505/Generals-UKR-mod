# A19-BarCheck.ps1 - is a command set on the bar? Counts distinct colours in the slot-grid
# region (client 390-1010 x 825-935 at 1280x960): icon-filled slots are colourful, empty slots
# are grey placeholders. Prints a verdict line per capture.
param([string]$Paths)
Add-Type -AssemblyName System.Drawing
$Paths = @($Paths -split ',' | ForEach-Object { $_.Trim() })
foreach ($p in $Paths) {
  if (-not (Test-Path $p)) { Write-Output ("MISSING " + $p); continue }
  $img = [System.Drawing.Image]::FromFile((Resolve-Path $p))
  $bmp = New-Object System.Drawing.Bitmap($img); $img.Dispose()
  $set = New-Object 'System.Collections.Generic.HashSet[int]'
  for ($y = 825; $y -lt 935; $y += 3) {
    for ($x = 390; $x -lt 1010; $x += 3) { [void]$set.Add($bmp.GetPixel($x, $y).ToArgb()) }
  }
  $bmp.Dispose()
  Write-Output ("{0}: slot-region colours = {1}" -f (Split-Path $p -Leaf), $set.Count)
}
