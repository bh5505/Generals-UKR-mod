# A12f-Deploy3 - inspect the actual installed mod location
$um = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod'
Write-Host ('=== ' + $um)
if (Test-Path $um) {
  Get-ChildItem $um -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host ('  ' + $_.Name + '  ' + $(if ($_.PSIsContainer) { '<DIR>' } else { $_.Length.ToString() + '  ' + $_.LastWriteTime }))
  }
}
Write-Host '=== deployed archive identity ==='
$big = Join-Path $um 'UkraineMod.big'
if (Test-Path $big) {
  $i = Get-Item $big
  Write-Host ('  size=' + $i.Length + ' mtime=' + $i.LastWriteTime)
  $h = Get-FileHash $big -Algorithm SHA256
  Write-Host ('  sha256=' + $h.Hash)
}
Write-Host '=== dist archive for comparison ==='
$d = 'mod\dist\UkraineMod.big'
if (Test-Path $d) {
  $i = Get-Item $d
  Write-Host ('  size=' + $i.Length + ' mtime=' + $i.LastWriteTime)
  $h = Get-FileHash $d -Algorithm SHA256
  Write-Host ('  sha256=' + $h.Hash)
}
