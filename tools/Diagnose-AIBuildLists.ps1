# Diagnose-AIBuildLists.ps1
# Concrete check: does every object named in the Ukraine AI data actually exist, and does every
# Ukraine side have a SkirmishBuildList? An AI whose build list is missing or names dead objects
# can fail to establish itself, which the victory system reads as "no objects" -> instant loss/win.
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$aiFile = Join-Path $root 'mod\uk\Data\INI\AIData\UkraineAIData.ini'
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'

# --- all defined object names (our tree) ---
$defined = @{}
foreach ($f in (Get-ChildItem $objDir -Filter 'Ukr-*.ini')) {
  foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?m)^Object\s+(\S+)')) {
    $defined[$m.Groups[1].Value] = $true
  }
}
# plus retail object names, so a legitimate retail reference is not flagged
$retail = @{}
foreach ($f in (Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI\Object') -Filter '*.ini' -ErrorAction SilentlyContinue)) {
  foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName), '(?m)^Object\s+(\S+)')) {
    $retail[$m.Groups[1].Value] = $true
  }
}
'objects: overlay=' + $defined.Count + '  retail=' + $retail.Count
''

$lines = [System.IO.File]::ReadAllLines($aiFile)

'=== SideInfo blocks present ==='
$sideInfo = [regex]::Matches([System.IO.File]::ReadAllText($aiFile), '(?m)^\s*SideInfo\s+(\S+)') | ForEach-Object { $_.Groups[1].Value }
$sideInfo | ForEach-Object { '   ' + $_ }
''
'=== SkirmishBuildList blocks present ==='
$sbl = [regex]::Matches([System.IO.File]::ReadAllText($aiFile), '(?m)^\s*SkirmishBuildList\s+(\S+)') | ForEach-Object { $_.Groups[1].Value }
$sbl | ForEach-Object { '   ' + $_ }
''
'=== sides that have SideInfo but NO SkirmishBuildList ==='
$noSbl = @()
foreach ($s in $sideInfo) {
  # a build list is named after the side
  if ($sbl -notcontains $s) { $noSbl += $s }
}
if ($noSbl.Count -eq 0) { '   none (every SideInfo has a build list)' }
else { $noSbl | ForEach-Object { '   *** MISSING BUILD LIST: ' + $_ } }
''
'=== every object referenced in the AI file that does not exist ==='
$bad = @()
foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($aiFile), '(?m)^\s*(?:Building|Unit|Defense|Structure|Object|BaseDefenseStructure\d|ResourceGatherer|Team)\s*=\s*(Ukr_\S+)')) {
  $n = $m.Groups[1].Value
  if (-not $defined.ContainsKey($n) -and -not $retail.ContainsKey($n)) { $bad += $n }
}
$bad = $bad | Select-Object -Unique
'   missing object references: ' + $bad.Count
$bad | ForEach-Object { '      *** ' + $_ }
