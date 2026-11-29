# FixHoles.ps1
# Converts the 16 hole ObjectReskins (of vanilla GLAHole) into appearance-only
# reskins of new per-side Ukrainian hole base objects, following the vanilla
# general-hole pattern (Chem_GLAHole / Demo_GLAHole: a full Object carrying
# Side/Prerequisites/RebuildHoleBehavior + per-building reskins that only
# override Draw).
#
# WHY: ObjectReskin is parsed against s_objectReskinFieldParseTable (Draw,
# Geometry*, FenceWidth, FenceXOffset, MaxSimultaneous*) ONLY. Side /
# Prerequisites / Behavior lines are unknown fields (skipped), the first End
# after the Draw blocks terminates the reskin, and the leftover Behavior
# sub-section lines become stray top-level tokens -> INI::load throws
# INI_UNKNOWN_TOKEN -> uncaught during init -> crash.
$ErrorActionPreference = 'Stop'
$iniPath = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
$vanPath = 'C:\Users\libby\Default Project\mod\work\INIZH\Data\INI\Object\FactionBuilding.ini'

$lines = [System.IO.File]::ReadAllLines($iniPath)
$van   = [System.IO.File]::ReadAllLines($vanPath)

# --- extract the vanilla GLAHole object body (Object..End) ---
$start = -1; $end = -1
for ($i = 0; $i -lt $van.Count; $i++) {
  if ($start -lt 0 -and $van[$i] -match '^Object\s+GLAHole\s*$') { $start = $i }
  elseif ($start -ge 0 -and $van[$i] -match '^End\s*$') { $end = $i; break }
}
if ($start -lt 0 -or $end -lt 0) { throw "GLAHole object not found in $vanPath" }
$hole = $van[$start..$end]
Write-Output ("vanilla GLAHole: lines {0}..{1} ({2} lines)" -f ($start+1), ($end+1), $hole.Count)

# --- build one base hole object from the vanilla clone ---
function New-HoleBase([string]$name, [string]$side, [string]$prereq, [string]$worker) {
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($l in $hole) {
    if ($l -match '^Object\s+GLAHole\s*$')                  { $out.Add("Object $name"); continue }
    if ($l -match '^\s*Side\s*=\s*GLA\s*$')                 { $out.Add(("  Side              = {0}" -f $side)); continue }
    if ($l -match '^\s*Object\s*=\s*GLACommandCenter\s*$')  { $out.Add(("    Object = {0}" -f $prereq)); continue }
    if ($l -match '^\s*WorkerObjectName\s*=')               { $out.Add(("    WorkerObjectName          = {0}" -f $worker)); continue }
    $out.Add($l)
  }
  return ,$out
}

$bases = @()
foreach ($spec in @(
  @('Ukr_GLAHoleBase',        'Ukraine',           'Ukr_GLACommandCenter',          'Ukr_GLAInfantryWorker'),
  @('Ukr_Zel_GLAHoleBase',    'UkraineZelenskyy',  'Ukr_Zel_UkraineCommandCenter',  'Ukr_Zel_GLAInfantryWorker'),
  @('Ukr_Hrom_GLAHoleBase',   'UkraineHrom',       'Ukr_Hrom_UkraineCommandCenter', 'Ukr_Hrom_GLAInfantryWorker'),
  @('Ukr_Melnik_GLAHoleBase', 'UkraineMelnyk',     'Ukr_Melnik_UkraineCommandCenter','Ukr_Melnik_GLAInfantryWorker')
)) {
  $bases += (New-HoleBase $spec[0] $spec[1] $spec[2] $spec[3])
}
Write-Output ("base objects built: {0} lines total" -f $bases.Count)

# --- locate first reskin (insertion point for the bases) ---
$firstReskin = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^ObjectReskin\s') { $firstReskin = $i; break }
}
if ($firstReskin -lt 0) { throw "no ObjectReskin line found" }
Write-Output ("first reskin at line {0}" -f ($firstReskin+1))

$header = @(
  ';------------------------------------------------------------------------------',
  '; Ukrainian hole base objects (one per side). Patterned after the vanilla',
  '; general hole bases (Chem_GLAHole / Demo_GLAHole): full Objects carrying',
  '; Side, Prerequisites and RebuildHoleBehavior, with the per-building holes',
  '; defined below as appearance-only ObjectReskins of these bases.',
  '; (ObjectReskin can only override Draw/Geometry-family fields --',
  ';  s_objectReskinFieldParseTable -- so Side/Prerequisites/Behavior must',
  ';  live on the base object, otherwise the leftover lines break INI parsing.)',
  ';------------------------------------------------------------------------------'
)

# --- rewrite: strip Side/Prerequisites/RebuildHoleBehavior from reskin bodies ---
$out = New-Object System.Collections.Generic.List[string]
$mode = 'top'   # top | reskin | skipPrereq | skipBehavior
$counts = @{}
$names = @()
$i = 0
while ($i -lt $lines.Count) {
  $l = $lines[$i]
  if ($mode -eq 'top') {
    if ($l -match '^ObjectReskin\s+(\S+)\s+GLAHole\s*$') {
      $name = $Matches[1]
      if     ($name -like 'Ukr_Zel_*')    { $base = 'Ukr_Zel_GLAHoleBase' }
      elseif ($name -like 'Ukr_Hrom_*')   { $base = 'Ukr_Hrom_GLAHoleBase' }
      elseif ($name -like 'Ukr_Melnik_*') { $base = 'Ukr_Melnik_GLAHoleBase' }
      else                                { $base = 'Ukr_GLAHoleBase' }
      $counts[$base] = [int]$counts[$base] + 1
      $names += $name
      $out.Add(("ObjectReskin {0} {1}" -f $name, $base))
      $mode = 'reskin'
    }
    elseif ($l -match '^ObjectReskin\s') {
      Write-Output ("WARNING: reskin of non-GLAHole base left untouched: {0}" -f $l)
      $out.Add($l)
    }
    else { $out.Add($l) }
  }
  elseif ($mode -eq 'reskin') {
    if ($l -match '^End\s*$') {
      $out.Add($l)
      $mode = 'top'
    }
    elseif ($l -match '^\s*Side\s*=') {
      # dropped: not a reskin-table field; the base object carries Side
    }
    elseif ($l -match '^\s*Prerequisites\s*$') {
      $mode = 'skipPrereq'
    }
    elseif ($l -match '^\s*Behavior\s*=\s*RebuildHoleBehavior\b') {
      $mode = 'skipBehavior'
    }
    else { $out.Add($l) }
  }
  elseif ($mode -eq 'skipPrereq' -or $mode -eq 'skipBehavior') {
    if ($l -match '^\s*End\s*$') { $mode = 'reskin' }
    # section body + its End are dropped: not reskin-table fields
  }
  $i++
}
if ($mode -ne 'top') { throw "unbalanced reskin block at EOF (mode=$mode)" }

# --- assemble final file: original head + header + bases + rewritten tail ---
$final = New-Object System.Collections.Generic.List[string]
if ($firstReskin -gt 0) { foreach ($l in $out[0..($firstReskin-1)]) { $final.Add([string]$l) } }
foreach ($l in $header) { $final.Add([string]$l) }
foreach ($l in $bases)  { $final.Add([string]$l) }
for ($i = $firstReskin; $i -lt $out.Count; $i++) { $final.Add([string]$out[$i]) }

# --- backup + write ---
$backup = "$iniPath.bak_pre_holefix"
if (-not (Test-Path $backup)) { Copy-Item $iniPath $backup }
[System.IO.File]::WriteAllLines($iniPath, $final)

Write-Output ("reskins converted: {0}" -f ($names.Count))
foreach ($n in $names) { Write-Output ("  {0}" -f $n) }
foreach ($k in $counts.Keys) { Write-Output ("  base {0}: {1} reskins" -f $k, $counts[$k]) }
Write-Output ("file lines: {0} -> {1}" -f $lines.Count, $final.Count)
Write-Output ("backup: {0}" -f $backup)
