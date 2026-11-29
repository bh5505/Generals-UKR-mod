# A19-Watch.ps1 - watch for a free game window (another driver's session ended but the game
# lives), then attach and run this agent's steps. Usage:
#   A19-Watch.ps1 -StepsFile mod\work\qa\a19-steps-c.txt -MaxWaitSec 600
param(
  [string]$StepsFile = '',
  [int]$MaxWaitSec = 600,
  [int]$GraceSec = 20
)
$w = 'C:\Users\libby\Default Project'
$log = Join-Path $w 'mod\work\qa\a19c-drive.log'
$deadline = (Get-Date).AddSeconds($MaxWaitSec)
while ((Get-Date) -lt $deadline) {
  $g = @(Get-Process Generals -ErrorAction SilentlyContinue)
  if ($g.Count -gt 0) {
    $tail = Get-Content $log -Tail 1 -ErrorAction SilentlyContinue
    $age = ((Get-Date) - (Get-Item $log -ErrorAction SilentlyContinue).LastWriteTime).TotalSeconds
    if ($tail -match 'END alive=True' -and $age -gt 3) {
      Write-Output ("WINDOW: game alive, other driver ended {0:N0}s ago: {1}" -f $age, $tail)
      Start-Sleep -Seconds $GraceSec
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\A19-Drive.ps1') -Attach -StepsFile $StepsFile
      exit $LASTEXITCODE
    }
  }
  Start-Sleep -Seconds 10
}
Write-Output 'NO WINDOW within MaxWaitSec'
exit 1
