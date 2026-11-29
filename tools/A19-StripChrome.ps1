# A19-StripChrome.ps1 - remove the A19 CHROME-START..CHROME-END section from the INI safely.
$ErrorActionPreference = 'Stop'
$ini = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI'
$c = [System.Collections.Generic.List[string]](Get-Content $ini)
$s = -1; $e = -1
for ($i = 0; $i -lt $c.Count; $i++) {
  if ($c[$i] -match 'CHROME-START') { $s = $i }
  if ($c[$i] -match 'CHROME-END') { $e = $i }
}
if ($s -ge 0 -and $e -gt $s) {
  $c.RemoveRange($s, $e - $s + 1)
  [System.IO.File]::WriteAllLines((Resolve-Path $ini), $c, [System.Text.Encoding]::ASCII)
  Write-Host ('stripped ' + ($e - $s + 1) + ' lines')
} else {
  Write-Host 'no chrome section found'
}
(Get-Content $ini | Where-Object { $_ -match '^MappedImage' }).Count
