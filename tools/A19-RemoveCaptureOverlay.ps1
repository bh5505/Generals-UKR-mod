# A19-RemoveCaptureOverlay.ps1 - delete the scratch capture overlay (run when capture work ends).
param(
  [string]$Path = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\UkraineMod\zz_UkraineCapture.big'
)
if (Test-Path $Path) { Remove-Item $Path -Force; Write-Host "removed $Path" } else { Write-Host 'already gone' }
