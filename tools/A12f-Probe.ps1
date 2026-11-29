# A12f-Probe.ps1 - state probe: game process, Skirmish.ini, lock, deploy id
$ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
$sk = Join-Path $ud 'Skirmish.ini'
Write-Host '=== game process ==='
$gp = @(Get-Process Generals -ErrorAction SilentlyContinue)
if ($gp.Count -eq 0) { Write-Host 'none running' } else { $gp | ForEach-Object { Write-Host ('pid=' + $_.Id + ' start=' + $_.StartTime + ' responding=' + $_.Responding) } }
Write-Host '=== Skirmish.ini ==='
if (Test-Path $sk) {
  Write-Host ('path: ' + $sk)
  Write-Host ('mtime: ' + (Get-Item $sk).LastWriteTime)
  Get-Content $sk | ForEach-Object { Write-Host ('  ' + $_) }
} else { Write-Host 'absent' }
Write-Host '=== gamelock ==='
$lock = 'mod\work\.gamelock'
if (Test-Path $lock) {
  $i = Get-Item $lock
  Write-Host ('present, mtime=' + $i.LastWriteTime + ' age(min)=' + [Math]::Round(((Get-Date) - $i.LastWriteTime).TotalMinutes, 1))
  Write-Host ('content: ' + (Get-Content $lock -Raw))
} else { Write-Host 'absent' }
Write-Host '=== deployed big ==='
$big = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\UkraineMod.big'
if (Test-Path $big) { $b = Get-Item $big; Write-Host ($b.Length.ToString() + ' bytes  ' + $b.LastWriteTime) } else { Write-Host 'no installed mod .big' }
Write-Host '=== captures dir ==='
Write-Host ('evidence dir exists: ' + (Test-Path 'mod\work\qa\captures\evidence'))
