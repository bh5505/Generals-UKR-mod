# FinishCombatWiring.ps1 - close out the last three combat-package defects:
#   1. append the 2 command sets the objects reference (Ukr_TechnicalCommandSet, Ukr_ReconDroneCommandSet)
#   2. fix the malformed DescriptLabel  CONTROLBAR:ToolTipUkrRadarUpgrade  (no such CSF label)
#   3. the checker read "INI:1341" from a trailing comment - move the comment so it is not a token
param(
  [string]$CsIni  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [string]$BtnIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
  [string]$PkgDir = 'C:\Users\libby\Default Project\mod\work\gameplay\combat',
  [string]$Csf    = 'C:\Users\libby\Default Project\mod\uk\Data\English\generals.csf',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

# ---- 1. extract the 2 missing sets from the package ----
$cmd = Get-Content (Join-Path $PkgDir '04-commandsets-buttons-radar-upgrade.ini')
$want = @('Ukr_TechnicalCommandSet', 'Ukr_ReconDroneCommandSet')
$blocks = @{}
foreach ($n in $want) {
  $s = -1
  for ($i = 0; $i -lt $cmd.Count; $i++) { if ($cmd[$i] -match ('^\s*CommandSet\s+' + [regex]::Escape($n) + '\s*$')) { $s = $i; break } }
  if ($s -lt 0) { "  ! $n not found in package"; continue }
  $e = $s
  while ($e -lt $cmd.Count -and $cmd[$e] -notmatch '^\s*(End|END)\s*$') { $e++ }
  $blocks[$n] = @($cmd[$s..$e])
  "  $n : $($e - $s + 1) lines"
}

if ($Apply) {
  Copy-Item $CsIni ($CsIni + '.bak-finish') -Force
  Copy-Item $BtnIni ($BtnIni + '.bak-finish') -Force
  Add-Content $CsIni @('', '; ===== combat package: unit command sets =====')
  foreach ($n in $blocks.Keys) { Add-Content $CsIni $blocks[$n] }
}

# ---- 2. fix the description label ----
$btn = [System.IO.File]::ReadAllLines($BtnIni)
$fixed = 0
for ($i = 0; $i -lt $btn.Count; $i++) {
  if ($btn[$i] -match '^\s*DescriptLabel\s*=\s*CONTROLBAR:ToolTipUkrRadarUpgrade\s*$') {
    # point at the base radar tooltip that DOES exist
    $btn[$i] = '  DescriptLabel     = CONTROLBAR:ToolTipGLABuildRadarVan'
    $fixed++
  }
  # ---- 3. move the trailing comment so it is not parsed as a value token ----
  if ($btn[$i] -match '^(\s*ButtonImage\s*=\s*\S+)\s*;;\s*(.*)$') {
    $btn[$i] = $matches[1] + '   ; ' + $matches[2]
  }
  elseif ($btn[$i] -match '^(\s*ButtonImage\s*=\s*\S+)\s{2,};\s*(.*)$') {
    $keep = $matches[1]; $note = $matches[2]
    # keep the comment but ensure only one ';' and a space after the value
    $btn[$i] = $keep + '   ; ' + $note
  }
}
"description labels fixed: $fixed"
if ($Apply) { [System.IO.File]::WriteAllLines($BtnIni, $btn); 'APPLIED' } else { 'DRY RUN' }
