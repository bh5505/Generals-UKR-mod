# FixAcademyClassify.ps1 - repair "AcademyClassify = ACT_UPGRADE", which is not a valid value.
#
# The engine's academy categories are an enum of exactly three names (verified in
# ggc\Core\GameEngine\Include\Common\AcademyStats.h and the string table in AcademyStats.cpp):
#
#     ACT_NONE
#     ACT_UPGRADE_RADAR
#     ACT_SUPERPOWER
#
# "ACT_UPGRADE" is NOT one of them. INI::parseBitInIntEnum fails, the whole Upgrade block is
# rejected, and the game dies at boot with:
#     Release Crash ... Error parsing INI file 'Data\INI\Upgrade\ukraineupgrade.ini'
#          (Line: 'Upgrade Upgrade_UkrSalvage ')
# Note the reported line is the BLOCK HEADER, not the bad field, which is why this looks like a
# mystery parse error in an innocent line.
#
# Fix: map ACT_UPGRADE -> ACT_NONE. ACT_NONE is the neutral value used by every base-game upgrade
# that is not a radar upgrade (79 of 82 base upgrades omit AcademyClassify entirely; the 3 that set
# it use ACT_UPGRADE_RADAR). This changes no gameplay - AcademyClassify only tags entries for the
# Generals Challenge academy screen.
param(
  [string]$Dir = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [switch]$DryRun
)
$ErrorActionPreference = 'Stop'
$hits = Get-ChildItem $Dir -Recurse -Filter '*.ini' |
        Select-String -Pattern 'AcademyClassify\s*=\s*ACT_UPGRADE\s*$'
if (-not $hits) { 'nothing to fix'; exit 0 }

$byFile = $hits | Group-Object Path
$total = 0
foreach ($g in $byFile) {
  $path = $g.Name
  $lines = [System.Collections.Generic.List[string]](Get-Content $path)
  $n = 0
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^(\s*AcademyClassify\s*=\s*)ACT_UPGRADE\s*$') {
      $new = $matches[1] + 'ACT_NONE'
      "  {0} line {1}: [{2}] -> [{3}]" -f (Split-Path $path -Leaf), ($i + 1), $lines[$i].Trim(), $new.Trim()
      if (-not $DryRun) { $lines[$i] = $new }
      $n++
    }
  }
  if ($n -gt 0 -and -not $DryRun) {
    $bk = $path + '.bak-academyfix-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
    Copy-Item $path $bk -Force
    [System.IO.File]::WriteAllLines($path, $lines)
    "  wrote $path (backup $([System.IO.Path]::GetFileName($bk)))"
  }
  $total += $n
}
"lines fixed: $total"
if ($DryRun) { 'DRY RUN - nothing written'; exit 0 }
$left = Get-ChildItem $Dir -Recurse -Filter '*.ini' | Select-String -Pattern 'AcademyClassify\s*=\s*ACT_UPGRADE\s*$'
if ($left) { 'RESULT: FAIL - occurrences remain'; exit 1 }
'RESULT: PASS - no invalid AcademyClassify values remain'
exit 0
