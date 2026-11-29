# ApplyCombatAux.ps1 - apply the combat package's support files:
#   * Locomotor  Ukr_FPVAttackLocomotor   -> new Data\INI\Locomotor\UkraineLocomotor.ini
#   * Objects    chassis one/two/three    -> append to UkraineFaction.ini
#   * CommandButtons + CommandSets        -> append to the button/set lanes
#   * Upgrade    Upgrade_UkrRadar         -> already applied by AddRadarFix; skip duplicate
#
# WHY the locomotor matters (found by the combat agent): suicide damage is 3D but attack range is 2D
# (Weapon.cpp:84,:91). A drone dying at the default hover height computes a blast distance OUTSIDE its
# radius and deals zero damage. The purpose-built low-hover locomotor is what makes the ram work.
param(
  [string]$Ini    = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$BtnIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
  [string]$CsIni  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandSet\UkraineCommandSet.ini',
  [string]$PkgDir = 'C:\Users\libby\Default Project\mod\work\gameplay\combat',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

function SplitBlocks([string[]]$lines) {
  $out = @{}
  $cur = $null; $buf = @()
  $kinds = 'Object|CommandButton|CommandSet|Locomotor|Upgrade'
  foreach ($x in $lines) {
    if ($x -match "^\s*($kinds)\s+(\S+)\s*$") {
      if ($cur) { $out[$cur] = $buf }
      $cur = $matches[2]; $buf = @($x); continue
    }
    if ($cur) {
      $buf += $x
      if ($x -match '^\s*(End|END)\s*$') { $out[$cur] = $buf; $cur = $null; $buf = @() }
    }
  }
  if ($cur) { $out[$cur] = $buf }
  return $out
}

$aux = Get-Content (Join-Path $PkgDir '03-chassis-and-locomotor.ini')
$cmd = Get-Content (Join-Path $PkgDir '04-commandsets-buttons-radar-upgrade.ini')

$auxBlocks = SplitBlocks $aux
$cmdBlocks = SplitBlocks $cmd
"aux blocks: $($auxBlocks.Count)   cmd blocks: $($cmdBlocks.Count)"

# ---------- locomotor file ----------
$locoNames = @($auxBlocks.Keys | Where-Object { $auxBlocks[$_][0] -match '^\s*Locomotor' })
$locoDir = 'mod\uk\Data\INI\Locomotor'
$locoFile = Join-Path $locoDir 'UkraineLocomotor.ini'
$locoLines = @('; Ukraine locomotors - from the combat package (03-chassis-and-locomotor.ini)', '')
foreach ($n in $locoNames) { $locoLines += $auxBlocks[$n]; $locoLines += '' }
"locomotors extracted: $($locoNames.Count) -> $($locoNames -join ', ')"

# ---------- chassis objects ----------
$chassisNames = @($auxBlocks.Keys | Where-Object { $auxBlocks[$_][0] -match '^\s*Object' })
"chassis objects: $($chassisNames.Count) -> $($chassisNames -join ', ')"

# ---------- buttons and sets ----------
$btnNames = @($cmdBlocks.Keys | Where-Object { $cmdBlocks[$_][0] -match '^\s*CommandButton' })
$csNames = @($cmdBlocks.Keys | Where-Object { $cmdBlocks[$_][0] -match '^\s*CommandSet' })
"new buttons: $($btnNames.Count)   new sets: $($csNames.Count)"

# ---------- existing names we must be careful not to duplicate ----------
$existsBtn = @{}
foreach ($m in (Select-String -Path $BtnIni -Pattern '^\s*CommandButton\s+(\S+)')) { $existsBtn[$m.Matches[0].Groups[1].Value] = 1 }
$existsCs = @{}
foreach ($m in (Select-String -Path $CsIni -Pattern '^\s*CommandSet\s+(\S+)')) { $existsCs[$m.Matches[0].Groups[1].Value] = 1 }
$existsObj = @{}
foreach ($m in (Select-String -Path $Ini -Pattern '^Object\s+(\S+)')) { $existsObj[$m.Matches[0].Groups[1].Value] = 1 }

$addBtn = @(); $addCs = @(); $addObj = @()
foreach ($n in $btnNames) { if (-not $existsBtn.ContainsKey($n)) { $addBtn += ,@($n, $cmdBlocks[$n]) } else { "  button already exists, skipped: $n" } }
foreach ($n in $csNames) { if (-not $existsCs.ContainsKey($n)) { $addCs += ,@($n, $cmdBlocks[$n]) } else { "  SET EXISTS, must replace: $n" } }
foreach ($n in $chassisNames) { if (-not $existsObj.ContainsKey($n)) { $addObj += ,@($n, $auxBlocks[$n]) } else { "  object already exists, skipped: $n" } }

"to append: $($addBtn.Count) buttons, $($addObj.Count) objects"
"sets needing REPLACE: $($addCs.Count)"

if ($Apply) {
  New-Item -ItemType Directory -Force $locoDir | Out-Null
  [System.IO.File]::WriteAllLines($locoFile, $locoLines)
  Copy-Item $BtnIni ($BtnIni + '.bak-combat') -Force
  Copy-Item $CsIni ($CsIni + '.bak-combat') -Force
  Copy-Item $Ini ($Ini + '.bak-combat-aux') -Force

  # buttons
  Add-Content $BtnIni @('', '; ===== combat package buttons =====')
  foreach ($b in $addBtn) { Add-Content $BtnIni $b[1] }

  # command sets: replace existing block, else append
  $cs = [System.IO.File]::ReadAllLines($CsIni)
  $out = New-Object System.Collections.Generic.List[string]
  $i = 0
  $replaced = 0
  while ($i -lt $cs.Count) {
    if ($cs[$i] -match '^\s*CommandSet\s+(\S+)\s*$' -and $cmdBlocks.ContainsKey($matches[1]) -and $cs[$i] -match '^\s*CommandSet') {
      $nm = $matches[1]
      $j = $i
      while ($j -lt $cs.Count -and $cs[$j] -notmatch '^\s*(End|END)\s*$') { $j++ }
      foreach ($nl in $cmdBlocks[$nm]) { $out.Add($nl) }
      $replaced++
      $i = $j + 1
      continue
    }
    $out.Add($cs[$i]); $i++
  }
  Add-Content $CsIni ''
  Add-Content $CsIni '; ===== combat package command sets ====='
  foreach ($s in $addCs) { if (-not ($out -join "`n" -match ('CommandSet\s+' + [regex]::Escape($s[0])))) { Add-Content $CsIni $s[1] } }
  [System.IO.File]::WriteAllLines($CsIni, $out)

  # chassis objects
  Add-Content $Ini @('', '; ===== combat package chassis objects =====')
  foreach ($o in $addObj) { Add-Content $Ini $o[1] }

  "APPLIED"
} else { 'DRY RUN' }
