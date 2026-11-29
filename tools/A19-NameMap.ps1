# A19-NameMap.ps1 - resolve each Ukraine object's DisplayName through the shipped CSF.
$w = 'C:\Users\libby\Default Project'
$obj = [System.IO.File]::ReadAllLines((Join-Path $w 'mod\uk\Data\INI\Object\UkraineFaction.ini'))
$dump = Join-Path $env:TEMP 'csf-a19.txt'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CsfDump.ps1') -Path (Join-Path $w 'mod\uk\Data\English\generals.csf') 2>&1 | Set-Content -Path $dump -Encoding UTF8
$csf = @{}
foreach ($line in [System.IO.File]::ReadAllLines($dump)) {
  $tab = $line.IndexOf("`t")
  if ($tab -lt 1) { continue }
  $csf[$line.Substring(0, $tab)] = $line.Substring($tab + 1)
}
Remove-Item $dump -Force -ErrorAction SilentlyContinue
$inObj = $false; $name = ''; $disp = ''
foreach ($l in $obj) {
  if (-not $inObj -and $l -match '^Object\s+(\S+)') { $inObj = $true; $name = $Matches[1]; $disp = ''; continue }
  if ($inObj -and -not $disp -and $l -match '^\s*DisplayName\s*=\s*(\S+)') { $disp = $Matches[1] }
  if ($inObj -and $l -match '^End\s*$') {
    $text = ''
    if ($disp) { $key = $disp -replace '^SCIENCE:', 'SCIENCE:' -replace '^OBJECT:', 'OBJECT:' -replace '^CONTROLBAR:', 'CONTROLBAR:'
      if ($csf.ContainsKey($disp)) { $text = $csf[$disp] } elseif ($csf.ContainsKey(($disp -replace '^[A-Z]+:', ''))) { $text = $csf[$disp -replace '^[A-Z]+:', ''] } else { $text = '<unresolved>' } }
    '{0,-36} {1,-40} {2}' -f $name, $disp, $text
    $inObj = $false
  }
}
