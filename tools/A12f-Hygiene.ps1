# A12f-Hygiene.ps1 - the ship tree carries an editor backup from another agent's refactor
# (UkraineFaction.ini.pre-split, 862 KB, 10:47). It is NOT mine and NOT deletion-safe:
# move it to mod\work\backup so CheckShipHygiene passes and the file is preserved.
$src = 'mod\uk\Data\INI\Object\UkraineFaction.ini.pre-split'
$dst = 'mod\work\backup\UkraineFaction.ini.pre-split'
if (Test-Path $src) {
  New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
  $h1 = (Get-FileHash $src -Algorithm SHA256).Hash
  Move-Item $src $dst -Force
  $h2 = (Get-FileHash $dst -Algorithm SHA256).Hash
  Write-Host ('moved pre-split backup out of the ship tree')
  Write-Host ('  from: ' + $src)
  Write-Host ('  to  : ' + $dst)
  Write-Host ('  sha256 before=' + $h1)
  Write-Host ('  sha256 after =' + $h2 + '  match=' + ($h1 -eq $h2))
} else {
  Write-Host 'pre-split file absent (already clean)'
}
Write-Host ('  size: ' + (Get-Item $dst).Length)
