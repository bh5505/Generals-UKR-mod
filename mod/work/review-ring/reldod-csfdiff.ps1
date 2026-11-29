# reldod-csfdiff.ps1 - which CSF labels changed between the last snapshot and now. READ-ONLY.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$a = @{}; $b = @{}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-v220.tsv'))) {
  $i = $ln.IndexOf("`t"); if ($i -lt 1) { continue }
  $a[$ln.Substring(0,$i).Trim()] = $ln.Substring($i+1)
}
foreach ($ln in (Get-Content (Join-Path $w 'mod\work\review-ring\csf-dump.tsv'))) {
  $i = $ln.IndexOf("`t"); if ($i -lt 1) { continue }
  $b[$ln.Substring(0,$i).Trim()] = $ln.Substring($i+1)
}
$added = @($b.Keys | Where-Object { -not $a.ContainsKey($_) })
$removed = @($a.Keys | Where-Object { -not $b.ContainsKey($_) })
$changed = @($b.Keys | Where-Object { $a.ContainsKey($_) -and $a[$_] -ne $b[$_] })
"CSF added   : $($added.Count)"
"CSF removed : $($removed.Count)"
"CSF changed : $($changed.Count)"
""
if ($added.Count -gt 0) { '--- added ---'; $added | Sort-Object | ForEach-Object { "  $_ = $($b[$_])" } | Select-Object -First 40 }
if ($changed.Count -gt 0) { '--- changed ---'; $changed | Sort-Object | ForEach-Object { "  $_"; "     old: $($a[$_])"; "     new: $($b[$_])" } | Select-Object -First 60 }
if ($removed.Count -gt 0) { '--- removed ---'; $removed | Sort-Object | Select-Object -First 20 | ForEach-Object { "  $_" } }
