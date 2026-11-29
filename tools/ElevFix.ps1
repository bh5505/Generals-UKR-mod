# ElevFix.ps1 - must run ELEVATED. Removes the RUNASADMIN/WINXPSP3 AppCompat shims
# for both Generals exes (the source of the UAC "unknown publisher" prompt).
$log = 'C:\Users\libby\AppData\Local\Temp\opencode\elevfix.log'
$removed = @()
try {
  $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
  $p = Get-ItemProperty $k
  $names = @($p.PSObject.Properties | Where-Object { $_.Name -match 'Generals' } | ForEach-Object { $_.Name })
  foreach ($n in $names) {
    "before: $n = $($p.($n))" | Out-File $log -Encoding ascii -Append
    Remove-ItemProperty $k -Name $n
    $removed += $n
  }
  "ELEVFIX OK removed=$($removed.Count)" | Out-File $log -Encoding ascii -Append
} catch {
  "ELEVFIX ERROR: $($_.Exception.Message)" | Out-File $log -Encoding ascii -Append
}
# post-verify
try {
  $p2 = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers'
  $left = @($p2.PSObject.Properties | Where-Object { $_.Name -match 'Generals' } | ForEach-Object { $_.Name })
  "remaining generals entries: $($left.Count)" | Out-File $log -Encoding ascii -Append
} catch {
  "post-verify failed: $($_.Exception.Message)" | Out-File $log -Encoding ascii -Append
}
exit 0
