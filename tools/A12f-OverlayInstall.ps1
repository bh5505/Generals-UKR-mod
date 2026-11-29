# A12f-OverlayInstall.ps1 - pack and install the scratch capture overlay, verify, and log identity.
param([switch]$Remove)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$target = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\zz_UkraineCapture.big'
if ($Remove) {
  if (Test-Path $target) { Remove-Item $target -Force; Write-Host ('REMOVED ' + $target) } else { Write-Host 'overlay already absent' }
  Write-Host ('mod dir now contains:')
  Get-ChildItem (Split-Path $target) | ForEach-Object { Write-Host ('  ' + $_.Name) }
  exit 0
}
& (Join-Path $w 'tools\A19-MakeCaptureOverlay.ps1') 2>&1 | Select-Object -Last 4
if (-not (Test-Path $target)) { Write-Host 'FATAL overlay not installed'; exit 1 }
$i = Get-Item $target
Write-Host ('INSTALLED ' + $target)
Write-Host ('  size=' + $i.Length + ' mtime=' + $i.LastWriteTime)
Write-Host ('  sha256=' + (Get-FileHash $target -Algorithm SHA256).Hash)
Write-Host 'mod dir now contains:'
Get-ChildItem (Split-Path $target) | ForEach-Object { Write-Host ('  ' + $_.Name + '  ' + $_.Length) }
