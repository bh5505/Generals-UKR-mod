# Diagnose-Owner2.ps1 - SELF-TEST the Owner rule against retail.
# A rule that fires on retail is a wrong rule. Retail GLACommandCenter must pass it.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$retailDir = Join-Path $root 'mod\work\inizzh\Data\INI\Object'

'=== does ANY retail object declare Owner= ? ==='
$cnt = 0
foreach ($f in (Get-ChildItem $retailDir -Filter '*.ini')) {
  $t = [System.IO.File]::ReadAllText($f.FullName)
  $m = [regex]::Matches($t, '(?m)^\s*Owner\s*=\s*(.+)$')
  $cnt += $m.Count
}
'   retail Owner= lines: ' + $cnt

''
'=== retail GLACommandCenter: Side / Owner / KindOf ==='
foreach ($f in (Get-ChildItem $retailDir -Filter '*.ini')) {
  $t = [System.IO.File]::ReadAllText($f.FullName)
  if ($t -notmatch '(?m)^Object\s+GLACommandCenter\s*$') { continue }
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $s = ($lines | Select-String '(?m)^Object\s+GLACommandCenter\s*$').LineNumber
  '   file: ' + $f.Name
  for ($i=$s-1; $i -lt [Math]::Min($s+45,$lines.Count); $i++) {
    if ($lines[$i] -match '^\s*(Side|Owner|KindOf|MaxHealth|Geometry|CommandSet)\s*=') { '      ' + $lines[$i].Trim() }
    if ($lines[$i] -match '^\s*End\s*$' -and $i -gt ($s+5)) { break }
  }
  break
}

''
'=== does the ENGINE even read an Owner field for ThingTemplate? ==='
$src = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc'
$tf = Get-ChildItem $src -Recurse -Filter 'ThingTemplate.cpp' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($tf) {
  $l = [System.IO.File]::ReadAllLines($tf.FullName)
  for ($i=0; $i -lt $l.Count; $i++) {
    if ($l[$i] -match '^\s*\{\s*"Owner"' -or $l[$i] -match '"Side"' -or $l[$i] -match 'm_ownerMask|m_side') {
      '   L' + ($i+1) + ': ' + $l[$i].Trim()
    }
  }
}
