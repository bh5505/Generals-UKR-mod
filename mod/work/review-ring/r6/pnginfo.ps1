# pnginfo.ps1 - report PNG IHDR (colour type, bit depth) + a numeric silhouette read.
# ASCII only.
param([string]$Dir = 'mod\work\round6\out')
$files = @('t72.png','t64.png','abrams.png','trophy.png','cmdcenter.png','officershouse.png','shtab.png','cc-rear.png')
foreach ($f in $files) {
  $p = Join-Path $Dir $f
  if (-not (Test-Path $p)) { Write-Host ("MISSING " + $f); continue }
  $b = [IO.File]::ReadAllBytes($p)
  # IHDR: bytes 8..11 length, 12..15 'IHDR', 16..19 W, 20..23 H, 24 bitdepth, 25 colortype
  $w = ([int]$b[16] -shl 24) -bor ([int]$b[17] -shl 16) -bor ([int]$b[18] -shl 8) -bor [int]$b[19]
  $h = ([int]$b[20] -shl 24) -bor ([int]$b[21] -shl 16) -bor ([int]$b[22] -shl 8) -bor [int]$b[23]
  $bd = $b[24]; $ct = $b[25]
  Write-Host ("{0,-18} {1}x{2} bitdepth={3} colortype={4} ({5} B)" -f $f, $w, $h, $bd, $ct, $b.Length)
}
