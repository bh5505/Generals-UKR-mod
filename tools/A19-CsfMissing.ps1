# A19-CsfMissing.ps1 - labels referenced by our INIs that are NOT in the shipped CSF.
$ErrorActionPreference = 'Stop'
$proj = 'C:\Users\libby\Default Project'
$csf = @{}
foreach ($ln in (Get-Content (Join-Path $proj 'mod\work\ui\csf-dump.txt'))) {
  $i = $ln.IndexOf("`t")
  if ($i -gt 0) { $csf[$ln.Substring(0, $i).ToUpper()] = $ln.Substring($i + 1) }
}
$missing = New-Object System.Collections.Generic.List[string]
foreach ($f in (Get-ChildItem (Join-Path $proj 'mod\uk\Data\INI') -Recurse -Filter '*.ini')) {
  foreach ($m in (Select-String -Path $f.FullName -Pattern '^\s*(TextLabel|DescriptLabel|DisplayName|ButtonName)\s*=\s*(\S+)')) {
    $label = (($m.Matches[0].Groups[2].Value) -split ';')[0].Trim()
    if (-not $label) { continue }
    if (-not $csf.ContainsKey($label.ToUpper())) { $missing.Add((Split-Path -Leaf $f.Name) + ': ' + $label) }
  }
}
Write-Host ('labels referenced but missing from CSF: ' + $missing.Count)
$missing | Sort-Object -Unique | Select-Object -First 25
$missing | Sort-Object -Unique | Out-File (Join-Path $proj 'mod\work\ui\csf-missing.txt') -Encoding ASCII
