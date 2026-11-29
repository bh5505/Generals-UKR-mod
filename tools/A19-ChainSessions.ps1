# A19-ChainSessions.ps1 - run the remaining capture sessions in order, each through the
# lease-respecting session runner. Sessions fail soft: a failed session is skipped and the
# chain continues (retry the missed subjects by re-running the single steps file).
param([string[]]$Sessions = @('V1','I1','S1','V2','I2','V3','S2','W1','P1'))
$ErrorActionPreference = 'Continue'
Set-Location 'C:\Users\libby\Default Project'
foreach ($s in $Sessions) {
  Write-Host ('=== SESSION ' + $s + ' ===')
  & powershell -NoProfile -ExecutionPolicy Bypass -File tools\A19-RunSession.ps1 -StepsFile ('mod\work\qa\a19c-steps-' + $s + '.txt')
  Write-Host ('=== session ' + $s + ' done ===')
}
Write-Host 'CHAIN COMPLETE'
