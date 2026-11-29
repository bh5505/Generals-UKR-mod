# Diagnose-Sciences.ps1
# PlayerTemplate FactionUkraine declares:  IntrinsicSciences = SCIENCE_GLA SCIENCE_Ukr
# If a named Science does not exist, the template can fail to resolve and the player is created
# with a null template -> owns no objects -> defeated on frame 1 -> the other side "wins".
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'

# every Science defined anywhere in overlay + retail
$defined = @{}
foreach ($dir in @('mod\uk\Data\INI', 'mod\work\inizzh\Data\INI')) {
  foreach ($f in (Get-ChildItem (Join-Path $root $dir) -Recurse -Filter '*.ini' -ErrorAction SilentlyContinue)) {
    foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?m)^\s*Science\s+(\S+)')) {
      $defined[$m.Groups[1].Value] = $f.FullName.Replace($root+'\','')
    }
  }
}
'=== Sciences defined: ' + $defined.Count

''
'=== IntrinsicSciences on each Ukraine template, resolved ==='
$pt = Join-Path $root 'mod\uk\Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini'
$lines = [System.IO.File]::ReadAllLines($pt)
$bad = 0
for ($i=0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*PlayerTemplate\s+(\S+)') { $tmpl = $matches[1] }
  if ($lines[$i] -match '^\s*IntrinsicSciences\s*=\s*(.+)$') {
    $sci = $matches[1].Trim() -split '\s+'
    foreach ($s in $sci) {
      if ($defined.ContainsKey($s)) {
        '   OK   {0,-28} {1,-22} -> {2}' -f $tmpl, $s, $defined[$s]
      } else {
        '   FAIL {0,-28} {1,-22} *** SCIENCE NOT DEFINED ***' -f $tmpl, $s
        $bad++
      }
    }
  }
}
''
'   unresolved intrinsic sciences: ' + $bad

''
'=== the PurchaseScienceCommandSets each template points at ==='
foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($pt), '(?m)^\s*PurchaseScienceCommandSetRank\d\s*=\s*(\S+)')) {
  $n = $m.Groups[1].Value
  $found = Get-ChildItem (Join-Path $root 'mod\uk\Data\INI') -Recurse -Filter '*.ini' |
    Select-String -Pattern ('^\s*CommandSet\s+' + [regex]::Escape($n) + '\s*$') -List
  '   {0,-42} {1}' -f $n, $(if ($found) { 'OK' } else { '*** NOT DEFINED ***' })
}
