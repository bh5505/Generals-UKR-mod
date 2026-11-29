# CCXSwapTest.ps1 - prove the INI retarget UKRCMDHQ* -> UKRCCX* (or UKRCCT*) passes ValidateFaction.
#
# Writes a TEMPORARY copy of the faction INI with the Model=/Animation= lines swapped, runs
# ValidateFaction against the copy, and reports. The real INI is never modified (the integrator owns it).
param(
  [ValidateSet('UKRCCX', 'UKRCCT')][string]$Family = 'UKRCCX',
  [string]$Ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$Work = 'C:\Users\libby\Default Project\mod\work\ccx',
  [string]$Tools = 'C:\Users\libby\Default Project\tools'
)
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Work | Out-Null
$tmp = Join-Path $Work ('swap-' + $Family + '.ini')

$states = @('', '_D', '_E', '_N', '_DN', '_EN')
$lines = Get-Content $Ini
$modelEdits = 0; $animEdits = 0
for ($i = 0; $i -lt $lines.Count; $i++) {
  $ln = $lines[$i]
  # Model = UkrCmdHQ{_S}   (exact, non-EG only)
  $m = [regex]::Match($ln, '^(\s*Model\s*=\s*)UkrCmdHQ(_D|_E|_N|_DN|_EN)?(\s*)$')
  if ($m.Success) {
    $lines[$i] = $m.Groups[1].Value + $Family + $m.Groups[2].Value + $m.Groups[3].Value
    $modelEdits++
    continue
  }
  # Animation = UKRCMDHQ{_S}.UKRCMDHQ{_S}   (non-EG only)
  $a = [regex]::Match($ln, '^(\s*Animation\s*=\s*)UKRCMDHQ(_D|_E|_N|_DN|_EN)?\.UKRCMDHQ(_D|_E|_N|_DN|_EN)?(\s*)$')
  if ($a.Success) {
    $s = $a.Groups[2].Value
    $new = $Family + $s + '.' + $Family + $s
    $lines[$i] = $a.Groups[1].Value + $new + $a.Groups[4].Value
    $animEdits++
  }
}
[System.IO.File]::WriteAllLines($tmp, $lines, (New-Object System.Text.UTF8Encoding($false)))
"wrote $tmp"
"  Model= lines changed     : $modelEdits"
"  Animation= lines changed : $animEdits"
''
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Tools 'ValidateFaction.ps1') -Ini $tmp 2>&1 | Select-Object -Last 10
