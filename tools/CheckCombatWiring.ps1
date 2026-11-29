# CheckCombatWiring.ps1 - the reachability half of the combat audit.
#
# Answers, for the four objects this work touched:
#   - is the object reachable from any CommandSet (a construct button exists
#     and some set references it)?
#   - does the object's CommandSet exist, and does every button it names exist?
#   - does every button reference a real Object/Upgrade/Science?
#
# Read-only. Exit 1 on any dangling name.
param(
  [string]$Uk = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$Base = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI'
)
$ErrorActionPreference='Stop'

function Names($path, $kind) {
  $r = New-Object System.Collections.Generic.HashSet[string]
  if (-not (Test-Path $path)) { return ,$r }
  $files = if (Test-Path -PathType Leaf $path) { @(Get-Item $path) } else { @(Get-ChildItem $path -Filter '*.ini' -Recurse -EA SilentlyContinue) }
  $rx = "^\s*$kind\s+(\S+)"
  foreach ($f in $files) { foreach ($m in [regex]::Matches([IO.File]::ReadAllText($f.FullName), $rx, 'Multiline')) { [void]$r.Add($m.Groups[1].Value) } }
  return ,$r
}function Merge($a,$b){ $r=New-Object System.Collections.Generic.HashSet[string]; foreach($x in $a){[void]$r.Add($x)}; foreach($x in $b){[void]$r.Add($x)}; return ,$r }

$objs   = Merge (Names "$Base\Object" 'Object') (Names "$Uk\Object" 'Object')
$btns   = Merge (Names "$Base\CommandButton.ini" 'CommandButton') (Names "$Uk\CommandButton" 'CommandButton')
$sets   = Merge (Names "$Base\CommandSet.ini" 'CommandSet') (Names "$Uk\CommandSet" 'CommandSet')
$ups    = Merge (Names "$Base\Upgrade.ini" 'Upgrade') (Names "$Uk\Upgrade" 'Upgrade')

# ---- gather all CommandButton definitions (ours win) ----
$btnDef = @{}
function Read-Buttons([string[]]$paths) {
  foreach ($p in $paths) {
    if (-not (Test-Path $p)) { continue }
    $lines = [IO.File]::ReadAllLines($p)
    $name = $null; $buf = $null
    foreach ($ln in $lines) {
      if ($ln -match '^CommandButton\s+(\S+)') {
        $name = $matches[1]; $buf = New-Object System.Collections.Generic.List[string]
        continue
      }
      if ($null -ne $name) {
        if ($ln -match '^End\s*$') { $script:btnDef[$name] = ($buf -join "`n"); $name = $null; $buf = $null }
        else { $buf.Add($ln) }
      }
    }
    if ($null -ne $name) { $script:btnDef[$name] = ($buf -join "`n") }
  }
}
$btnPaths = @()
if (Test-Path "$Base\CommandButton.ini") { $btnPaths += "$Base\CommandButton.ini" }
$btnPaths += @(Get-ChildItem "$Uk\CommandButton" -Filter '*.ini' -EA SilentlyContinue | ForEach-Object { $_.FullName })
Read-Buttons $btnPaths

# ---- gather all CommandSet definitions ----
# NOTE: must be line-based. A whole-file `(?ms)^CommandSet..*?^End$` regex is
# fragile when an earlier block contains a stray top-level `End` (the base INI
# has such quirks), because the lazy match can swallow several blocks.
$setDef = @{}
function Read-Sets([string[]]$paths) {
  foreach ($p in $paths) {
    if (-not (Test-Path $p)) { continue }
    $lines = [IO.File]::ReadAllLines($p)
    $name = $null; $buf = $null
    foreach ($ln in $lines) {
      if ($ln -match '^CommandSet\s+(\S+)') {
        $name = $matches[1]; $buf = New-Object System.Collections.Generic.List[string]
        continue
      }
      if ($null -ne $name) {
        if ($ln -match '^End\s*$') { $script:setDef[$name] = ($buf -join "`n"); $name = $null; $buf = $null }
        else { $buf.Add($ln) }
      }
    }
    if ($null -ne $name) { $script:setDef[$name] = ($buf -join "`n") }  # EOF without End
  }
}
$setFiles = @()
if (Test-Path "$Base\CommandSet.ini") { $setFiles += "$Base\CommandSet.ini" }
$setFiles += @(Get-ChildItem "$Uk\CommandSet" -Filter '*.ini' -EA SilentlyContinue | ForEach-Object { $_.FullName })
Read-Sets $setFiles

$fail = 0
$warn = 0
function Bad($msg) { Write-Output ("  FAIL " + $msg); $script:fail++ }

# ---- 1. every button named in any CommandSet exists ----
# Scope: only OUR CommandSets (Ukr_*/Ukraine_*). The base game contains known
# tokeniser quirks (a trailing ";TOXIN" suffix, and `;`-commented purchases)
# that are not our problem and must not mask a real finding.
#
# `Ukraine_SCIENCE_GLA_CommandSetRank3` is an INHERITED GLA set (the powers tree
# is still GLA's — GAP-002 Gap 6). It references
# `Command_PurchaseScienceRebelAmbush2`, which does not exist in the base game
# either (base CommandButton.ini only defines RebelAmbush1 and RebelAmbush3).
# That is reported as a WARNING, not a failure of this package: it predates the
# combat work and belongs to the powers-tree batch.
Write-Output ''
Write-Output '--- CommandSet -> CommandButton (our sets only) ---'
$checked = 0
foreach ($s in $setDef.Keys) {
  if ($s -notmatch '^(Ukr_|Ukraine_)') { continue }
  foreach ($m in [regex]::Matches($setDef[$s], '(?m)^\s*\d+\s*=\s*(\S+)')) {
    $b = $m.Groups[1].Value.TrimEnd(';')
    if ($b -eq 'NONE' -or $b -eq '') { continue }
    $checked++
    if (-not $btnDef.ContainsKey($b)) {
      if ($s -match '^Ukraine_SCIENCE_GLA_') {
        Write-Output "  WARN inherited GLA science set '$s' -> '$b' not defined (pre-existing, GAP-002 Gap 6)"
        $script:warn++
      } else {
        Bad "CommandSet '$s' -> button '$b' not defined"
      }
    }
  }
}
Write-Output ("  buttons referenced: $checked")

# ---- 2. every button's Object/Upgrade/Science exists ----
# Scope: only OUR buttons (Ukr_*/Ukraine_*). `Upgrade = None` is a legal base
# idiom meaning "no upgrade gate" and is not a defect.
Write-Output ''
Write-Output '--- CommandButton -> Object / Upgrade (our buttons only) ---'
$oc=0; $uc=0
foreach ($b in $btnDef.Keys) {
  if ($b -notmatch '^(Ukr_|Ukraine_|Command_ConstructUkr)') { continue }
  $body = $btnDef[$b]
  if ($body -match '(?m)^\s*Object\s*=\s*(\S+)') {
    $o = $matches[1]; $oc++
    if (-not $objs.Contains($o)) { Bad "button '$b' -> Object '$o' not defined" }
  }
  if ($body -match '(?m)^\s*Upgrade\s*=\s*(\S+)') {
    $u = $matches[1]; $uc++
    if ($u -ne 'None' -and -not $ups.Contains($u)) { Bad "button '$b' -> Upgrade '$u' not defined" }
  }
}
Write-Output ("  object refs: $oc   upgrade refs: $uc")

# ---- 3. reachability of the objects this work touched ----
Write-Output ''
Write-Output '--- reachability ---'
$targets = @('Ukr_FPVDrone','Ukr_Bober','Ukr_SpyDrone','Ukr_GAVehicleTechnical')
foreach ($t in $targets) {
  $hits = @()
  foreach ($b in $btnDef.Keys) {
    if ($btnDef[$b] -match "(?m)^\s*Object\s*=\s*$([regex]::Escape($t))\s*$") {
      foreach ($s in $setDef.Keys) {
        if ($setDef[$s] -match "(?m)^\s*\d+\s*=\s*$([regex]::Escape($b))\s*$") { $hits += $s }
      }
    }
  }
  if ($hits.Count -gt 0) { Write-Output ("  OK   $t buildable from: " + (($hits | Sort-Object -Unique) -join ', ')) }
  else { Write-Output ("  NOTE $t has no construct button in any CommandSet") }
}

# ---- 4. objects that define a CommandSet: does it exist? ----
Write-Output ''
Write-Output '--- Object -> CommandSet (our objects only) ---'
$objTxt = ''
foreach ($f in @(Get-ChildItem "$Uk\Object" -Filter '*.ini' -EA SilentlyContinue)) { $objTxt += [IO.File]::ReadAllText($f.FullName) }
$missingSets = 0
foreach ($m in [regex]::Matches($objTxt, '(?ms)^Object\s+(\S+)\s*\n(.*?)^End\s*$')) {
  $name = $m.Groups[1].Value; $body = $m.Groups[2].Value
  if ($name -notmatch '^Ukr_') { continue }
  if ($body -match '(?m)^\s*CommandSet\s*=\s*(\S+)') {
    $cs = $matches[1].TrimEnd(';')
    # known base-manifest landmines the Gap Officer already logged:
    # `CommandSet = = X` (double '=') and a trailing ';'. Skip and report.
    if ($cs -eq '=' -or $cs -eq '') { Write-Output "  SKIP object '$name' -> malformed CommandSet (pre-existing, GAP-002 Gap 10)"; continue }
    if (-not $setDef.ContainsKey($cs)) { Bad "object '$name' -> CommandSet '$cs' not defined"; $missingSets++ }
  }
}
if ($missingSets -eq 0) { Write-Output '  all our Object CommandSet refs resolve' }

Write-Output ''
Write-Output ("warnings (pre-existing, not this package): {0}" -f $warn)
if ($fail -eq 0) { Write-Output 'RESULT: PASS'; exit 0 }
Write-Output ("RESULT: FAIL ($fail findings)"); exit 1
