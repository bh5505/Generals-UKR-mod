# CheckDisplayNames.ps1 - every object the player can see must have a Ukrainian, unique label.
#
# WHY: three separate passes have each claimed to fix "the faction still shows GLA names", and the Red
# Team still measured 33/49 at one point. Counting raw CSF lines proves nothing; what matters is the
# label each OBJECT actually renders, resolved through the shipped CSF.
#
# CHECKS
#   1. every Object/ObjectReskin has a DisplayName
#   2. every DisplayName resolves in our shipped CSF (an unresolved key renders as the raw key)
#   3. no two objects render the SAME text (four objects were once all called "Worker")
#   4. the resolved text does not contain a GLA/USA/China identity word
param(
  [string]$IniDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$Csf    = 'C:\Users\libby\Default Project\mod\uk\Data\English\generals.csf'
)
$ErrorActionPreference = 'Stop'

# ---------- read the shipped CSF via the PROVEN dumper ----------
# (my first attempt hand-rolled the CSF reader and returned 0 labels for a 6763-label file - the
# existing CsfDump.ps1 already handles flags/encoding correctly, so use it instead of reinventing it)
$table = @{}
$dump = Join-Path $env:TEMP ('csf-' + [guid]::NewGuid().ToString('N') + '.txt')
& powershell -NoProfile -ExecutionPolicy Bypass -File 'C:\Users\libby\Default Project\tools\CsfDump.ps1' -Path $Csf 2>&1 |
  Set-Content -Path $dump -Encoding UTF8
foreach ($line in [System.IO.File]::ReadAllLines($dump)) {
  $tab = $line.IndexOf("`t")
  if ($tab -lt 1) { continue }
  $k = $line.Substring(0, $tab)
  $v = $line.Substring($tab + 1)
  if (-not $table.ContainsKey($k)) { $table[$k] = $v }
}
Remove-Item $dump -Force -ErrorAction SilentlyContinue
"CSF labels read: $($table.Count)"
# ---------- collect objects and their labels ----------
$objs = @()
foreach ($f in (Get-ChildItem $IniDir -Filter '*.ini')) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^(Object|ObjectReskin)\s+(\S+)\s*$') {
      if ($cur) { $objs += $cur }
      $cur = @{ Name = $matches[2]; File = $f.Name; Line = ($i + 1); Display = $null }
      continue
    }
    if ($cur -and $lines[$i] -match '^\s*DisplayName\s*=\s*(\S+)') { $cur.Display = $matches[1] }
    if ($cur -and $lines[$i] -match '^End\s*$') { $objs += $cur; $cur = $null }
  }
  if ($cur) { $objs += $cur }
}
"objects found: $($objs.Count)"

$fails = New-Object System.Collections.Generic.List[string]
$rendered = @{}

foreach ($o in $objs) {
  if (-not $o.Display) { $fails.Add(('NO DISPLAYNAME   {0}  ({1}:{2})' -f $o.Name, $o.File, $o.Line)); continue }
  if (-not $table.ContainsKey($o.Display)) {
    $fails.Add(('UNRESOLVED KEY   {0,-30} -> {1}' -f $o.Name, $o.Display)); continue
  }
  $txt = $table[$o.Display]
  if (-not $txt) { $fails.Add(('EMPTY TEXT       {0,-30} -> {1}' -f $o.Name, $o.Display)); continue }
  if ($txt -match '\b(GLA|USA|China|Chinese|American)\b') {
    $fails.Add(('FOREIGN TEXT     {0,-30} -> "{1}"' -f $o.Name, $txt))
  }
  # Per-general variants are the SAME building deliberately: Ukr_Zel_UkraineCommandCenter IS the
  # Command Post, for Zelenskyy. Two different units sharing a name is the bug (two tanks were both
  # "Scorpion"); a general-prefixed clone sharing it is correct joining of the same concept. So the
  # duplicate check compares BASE object families, with the general prefix stripped.
  $family = (($o.Name -replace "^Ukr_", "") -replace "^(Zel|Hrom|Melnik)_", "") -replace "^(GLA|Ukraine)", ""
  if ($rendered.ContainsKey($txt)) {
    $otherFamily = $rendered[$txt].Family
    if ($otherFamily -ne $family) {
      $fails.Add(('DUPLICATE NAME   "{0}"  shared by {1} and {2}' -f $txt, $rendered[$txt].Name, $o.Name))
    }
  } else { $rendered[$txt] = @{ Name = $o.Name; Family = $family } }
}

''
'=== CheckDisplayNames summary ==='
"objects checked : $($objs.Count)"
"distinct names  : $($rendered.Count)"
"FAILURES        : $($fails.Count)"
$fails | Sort-Object -Unique | ForEach-Object { '  ' + $_ }
''
if ($fails.Count -eq 0) { 'RESULT: PASS'; exit 0 } else { 'RESULT: FAIL'; exit 1 }
