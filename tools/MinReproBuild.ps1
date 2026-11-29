# MinReproBuild.ps1 - build a MINIMAL crashing overlay by construction, from the EMPTY set up.
#
# WHY THIS DIRECTION (and why it is not what was tried before):
#   Bisecting DOWN from the 16-file overlay deletes files, which breaks cross-references and
#   produces a NEW crash that masks the first. Building UP from an empty overlay never masks:
#   the previous step was proven bootable, so the first step that flips BOOTED -> CRASHED
#   introduced the defect, with no interference from files that are not there yet.
#
# THE ONE THING BISECTING-DOWN GOT WRONG THAT THIS FIXES:
#   The order in the brief ("PlayerTemplate -> Science -> ...") is NOT the engine's order.
#   The engine's real order is fixed by GameEngine::init() (GameEngine.cpp:504-618) plus the
#   subsystem init() bodies. This script uses the MEASURED order.
#
# Every step is reference-closed against the RETAIL tree by CheckReferences.ps1, so a step can
# never be "crashing because something it names does not exist yet" unless that is recorded here
# as a genuine, unavoidable dependency.
param(
  [string]$Out  = 'C:\Users\libby\Default Project\mod\work\minrepro',
  [string]$Our  = 'C:\Users\libby\Default Project\mod\uk',
  [string]$Base = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI',
  [switch]$KeepSteps
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$stepsRoot = Join-Path $Out 'steps'
if (Test-Path $stepsRoot) { Remove-Item $stepsRoot -Recurse -Force }
New-Item -ItemType Directory -Force $stepsRoot | Out-Null

# ---- ENGINE LOAD ORDER, measured from source. See MANIFEST.md for the citation per row. ----
# 01 Science        GameEngine.cpp:504  initSubsystem(TheScienceStore, "Data\INI\Science")
# 02 Speech         GameAudio.cpp:227   ini.loadFileDirectory("Data\INI\Speech")  (inside TheAudio, GameEngine.cpp:515)
# 03 PlayerTemplate GameEngine.cpp:534  initSubsystem(ThePlayerTemplateStore, "Data\INI\PlayerTemplate")
# 04 Weapon         GameEngine.cpp:545  initSubsystem(TheWeaponStore, "Data\INI\Weapon")
# 05 OCL            GameEngine.cpp:546  initSubsystem(TheObjectCreationListStore, "Data\INI\ObjectCreationList")
# 06 Locomotor      GameEngine.cpp:547  initSubsystem(TheLocomotorStore, "Data\INI\Locomotor")
# 07 SpecialPower   GameEngine.cpp:548  initSubsystem(TheSpecialPowerStore, "Data\INI\SpecialPower")
# 08 Object         GameEngine.cpp:562  initSubsystem(TheThingFactory, "Data\INI\Object")
# 09 Upgrade        GameEngine.cpp:576  initSubsystem(TheUpgradeCenter, "Data\INI\Upgrade")
# 10 MappedImages   Image.cpp:265-271   ImageCollection::load(512)  (inside TheGameClient, :577)
# 11 Eva            Eva.cpp:257         ini.loadFileDirectory("Data\INI\Eva")   (inside TheGameClient)
# 12 CommandButton  ControlBar.cpp:1069 ini.loadFileDirectory("Data\INI\CommandButton") (inside GameClient)
# 13 CommandSet     ControlBar.cpp:1072 ini.loadFileDirectory("Data\INI\CommandSet")
# 14 ControlBarScheme ControlBarScheme.cpp:1024  (inside ControlBar::init, :1079)
# 15 AIData         GameEngine.cpp:587  initSubsystem(TheAI, "Data\INI\AIData")
$order = @(
  @{ N = 1;  Tag = 'Science';          Files = @('Data\INI\Science\UkraineScience.ini') },
  @{ N = 2;  Tag = 'Speech';           Files = @('Data\INI\Speech\EvaUkrainian.ini') },
  @{ N = 3;  Tag = 'PlayerTemplate';   Files = @('Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini') },
  @{ N = 4;  Tag = 'Weapon';           Files = @('Data\INI\Weapon\UkraineWeapon.ini') },
  @{ N = 5;  Tag = 'OCL';              Files = @('Data\INI\ObjectCreationList\UkraineOCL.ini') },
  @{ N = 6;  Tag = 'Locomotor';        Files = @('Data\INI\Locomotor\UkraineLocomotor.ini') },
  @{ N = 7;  Tag = 'SpecialPower';     Files = @('Data\INI\SpecialPower\UkraineSpecialPower.ini') },
  @{ N = 8;  Tag = 'Object';           Files = @('Data\INI\Object\UkraineFaction.ini') },
  @{ N = 9;  Tag = 'Upgrade';          Files = @('Data\INI\Upgrade\UkraineUpgrade.ini') },
  # NOTE: our file lives in HandCreated\, which Image.cpp:271 does load (loadDirectory is
  # non-recursive, so the subdirectory is MANDATORY for it to be seen at all).
  @{ N = 10; Tag = 'MappedImages';     Files = @('Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI') },
  @{ N = 11; Tag = 'Eva';              Files = @('Data\INI\Eva.ini') },
  @{ N = 12; Tag = 'CommandButton';    Files = @('Data\INI\CommandButton\UkraineCommandButton.ini','Data\INI\CommandButton\UkraineHandwrittenButtons.ini') },
  @{ N = 13; Tag = 'CommandSet';       Files = @('Data\INI\CommandSet\UkraineCommandSet.ini') },
  @{ N = 14; Tag = 'ControlBarScheme'; Files = @('Data\INI\ControlBarScheme\UkraineControlBarScheme.ini') },
  @{ N = 15; Tag = 'AIData';           Files = @('Data\INI\AIData\UkraineAIData.ini') }
)

$cum = New-Object System.Collections.Generic.List[string]
$log = New-Object System.Collections.Generic.List[string]
$log.Add('# MinRepro build log - cumulative overlay, one engine-load step at a time')
$log.Add('')
$log.Add('| step | adds | cumulative files | CheckReferences (ours+retail) | dangling |')
$log.Add('|---|---|---|---|---|')

# Step 00 = the EMPTY overlay. This is the control the whole method rests on.
$log.Add('| 00 | *(nothing)* | 0 | PASS (vacuous) | 0 |')

foreach ($s in $order) {
  foreach ($f in $s.Files) { $cum.Add($f) }

  $dst = Join-Path $stepsRoot ('{0:d2}-{1}' -f $s.N, $s.Tag)
  New-Item -ItemType Directory -Force $dst | Out-Null
  foreach ($rel in $cum) {
    $src = Join-Path $Our $rel
    if (-not (Test-Path $src)) { throw "missing source file: $src" }
    $t = Join-Path $dst $rel
    New-Item -ItemType Directory -Force (Split-Path $t -Parent) | Out-Null
    Copy-Item $src $t -Force
  }

  # ---- reference-closure gate against RETAIL only ----
  $iniDir = Join-Path $dst 'Data\INI'
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckReferences.ps1') `
        -OurDir $iniDir -BaseDir $Base 2>&1
  $resLine = ($o | Select-String 'RESULT:').Line
  $res = if ($resLine) { ($resLine -replace 'RESULT:\s*','').Trim() } else { 'ERROR' }
  $dang = ($o | Select-String 'DANGLING references:').Line
  $count = if ($dang) { ($dang -replace 'DANGLING references:\s*','').Trim() } else { '?' }

  $added = ($s.Files | ForEach-Object { Split-Path $_ -Leaf }) -join ', '
  $log.Add(('| {0:d2} | {1} | {2} | {3} | {4} |' -f $s.N, $added, $cum.Count, $res, $count))
  "{0:d2} {1,-18} files={2,-2} CheckReferences={3} dangling={4}" -f $s.N, $s.Tag, $cum.Count, $res, $count

  # record the first 12 dangling refs for the failing step (this is the actionable evidence)
  if ($res -ne 'PASS') {
    $o | Select-String 'NOT IN LIVE|NOT IN LIVE WEAPON|NOT IN LIVE LOCOMOTOR' | Select-Object -First 12 |
      ForEach-Object { "      " + $_.Line.Trim() }
  }
}

$log | Set-Content (Join-Path $Out 'BUILD-LOG.md') -Encoding UTF8
"written: $(Join-Path $Out 'BUILD-LOG.md')"

# ---- the FULL set is step 15; it must reproduce the known crash (control for the method) ----
$full = Join-Path $stepsRoot '15-AIData'
Copy-Item (Join-Path $Our '*') $full -Recurse -Force
"full overlay staged at: $full"
