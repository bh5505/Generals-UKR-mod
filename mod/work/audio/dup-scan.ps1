# dup-scan.ps1 -- byte-duplicate census of shipped Ukraine clips.
param([string]$Dir = "C:\Users\libby\Default Project\mod\uk\Data\Audio\Sounds")
$f = Get-ChildItem $Dir -Filter *.wav -File
$h = @{}
foreach ($x in $f) {
  $k = (Get-FileHash $x.FullName -Algorithm SHA256).Hash
  if (-not $h.ContainsKey($k)) { $h[$k] = New-Object System.Collections.ArrayList }
  [void]$h[$k].Add([IO.Path]::GetFileNameWithoutExtension($x.Name))
}
$groups = $h.Keys | Where-Object { $h[$_].Count -gt 1 }
"TOTAL_FILES=" + $f.Count | Write-Output
"DISTINCT_BYTES=" + $h.Count | Write-Output
"DUP_GROUPS=" + @($groups).Count | Write-Output
"CLIPS_IN_DUP_GROUPS=" + (@($groups) | ForEach-Object { $h[$_].Count } | Measure-Object -Sum).Sum | Write-Output
""
"clips in a duplicated group:"
foreach ($g in ($groups | Sort-Object { -$h[$_].Count })) {
  "  [" + $h[$g].Count + "] " + ($h[$g] -join ', ')
}
