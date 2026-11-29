param([string]$Path)
$t = Get-Content $Path
$pat = 'DebugGetLogFileName|g_LogFileName|fopen\(|setLogFileName|InitDebug'
$hits = $t | Select-String -Pattern $pat
foreach ($h in $hits) {
  $s = $h.LineNumber
  for ($i = $s; $i -le [Math]::Min($s + 14, $t.Count); $i++) {
    Write-Output ("{0}: {1}" -f ($i + 1), $t[$i])
  }
  Write-Output '---'
}
