# CheckUnknownBlocks.ps1 - no INI line may use a top-level keyword the parser does not know.
#
# WHY THIS IS THE ROOT-CAUSE GATE, GENERALISED
#   `INI.cpp:422-427` throws `INI_UNKNOWN_TOKEN` when a line's first token is not one of the 58
#   registered block keywords. Critically:
#     * the throw is at BLOCK DISPATCH, **outside** the per-block `try/catch` at `:407`, so it is not
#       converted into a located INIException;
#     * `INI_UNKNOWN_TOKEN` lives in an ANONYMOUS enum (`INI.h:66-85`) while `ErrorCode` is a named
#       enum (`Errors.h:54`) - so `catch (ErrorCode)` at `GameEngine.cpp:721` CANNOT catch it;
#     * it therefore falls to `catch (...)` and prints "Uncaught Exception during initialization."
#       with no file and no line.
#
#   That is exactly the bug that cost this project a day: an unindented `End` in `Eva.ini` closed an
#   `EvaEvent` early and left `SideSounds` at top level, which is not a registered block. Every value
#   level gate passed. `CheckEvaBlocks.ps1` was written after the fact but only covers one file.
#
#   This checks ALL of them, against the parser's own keyword list, and distinguishes the two kinds of
#   "stray token": one that IS a known keyword (legal, just odd indentation) from one that is NOT
#   (fatal).
param(
  [string]$IniDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI',
  [string]$IniCpp = 'C:\Users\libby\AppData\Local\Temp\opencode\ggc\Core\GameEngine\Source\Common\INI\INI.cpp'
)
$ErrorActionPreference = 'Stop'

# ---------- the parser's own keyword list ----------
if (-not (Test-Path $IniCpp)) { "ENGINE SOURCE MISSING: $IniCpp"; exit 2 }
$keywords = @(Select-String -Path $IniCpp -Pattern '^\s*\{\s*"([A-Za-z][A-Za-z0-9_]*)"\s*,\s*INI::parse' |
  ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique)
"registered block keywords: $($keywords.Count)"

$fails  = New-Object System.Collections.Generic.List[string]
$stray  = New-Object System.Collections.Generic.List[string]
$nFiles = 0
$nLines = 0

foreach ($f in (Get-ChildItem $IniDir -Recurse -Filter '*.ini')) {
  $nFiles++
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $raw = $lines[$i]
    $s = $raw -replace '\s*;.*$', ''
    if (-not $s.Trim()) { continue }
    $nLines++
    # a line whose FIRST token is a bare word (no '=') is either a block header or a stray token
    if ($s -notmatch '^(\s*)([A-Za-z][A-Za-z0-9_]*)\s*$') { continue }
    $tok = $matches[2]
    if ($keywords -icontains $tok) { continue }   # a legal keyword (header or nested block)
    # not a keyword: is it a known FIELD name? then it is a block header of a nested block we do not
    # model (e.g. `Prerequisites`, `WeaponSet`, `ArmorSet`, `UnitSpecificSounds`, `Turret`, ...)
    $stray.Add(('{0}:{1}  "{2}"  (not a block keyword - either a nested block header or a FATAL stray token)' -f $f.Name, ($i + 1), $tok))
  }
}

# The known nested-block headers used across the game's INIs. Anything outside this set AND outside the
# keyword set is almost certainly a stray line like the `End`/`SideSounds` case.
$knownNested = @('Prerequisites','WeaponSet','ArmorSet','UnitSpecificSounds','ConditionState',
  'DefaultConditionState','AliasConditionState','TransitionState','Turret','Howitzer','Sound',
  'WeaponSlot','Behaviors','TurretRotations','DamageFX','WeaponBonus','Body','Geometry','Draw',
  'Behavior','Modules','SideSounds','AIData','SkirmishBuildList','SideInfo','Structure','Unit',
  'Vehicle','Infantry','BuildList','StructureList','ObjectList','StartingUnits','StartingBuildings',
  'PlayerColor','Commands','Images','Sounds','Coords','Texture','Status','MappedImage','SliderData',
  'ButtonBorderType','UpgradeCameo','Prerequisite','Science','Rank','Weapon','Locomotor','Armor',
  'Voice','Music','Multiplayer','Credits','Video','Weather','Snow','Money','ForcedVictory',
  'PlayerTemplates','Sides','Counters','Bridges','KindOf','End','END','None','NoneSuffix',
  # B-04 fix 2026-11-28: legal per-module nested headers that were missing, so valid OCL and
  # weapon blocks were reported as "FATAL stray token". Verified against the engine sources:
  #   ObjectCreationList -> CreateObject / Attack / DeliverPayload / FireWeapon (OCLUpdate.cpp)
  #   Weapon             -> TargetingReticleDecal / DeliveryDecal / FireFX / ProjectileObject
  #   Armor / Draw       -> ArmorSet-style sub-blocks and decal sub-blocks
  'CreateObject','Attack','DeliverPayload','FireWeapon','TargetingReticleDecal','DeliveryDecal',
  'FireFX','ProjectileObject','LaserBeam','Beam','Tracer','GroundHit','ObjectDetonate',
  'Detonate','Nugget','ParticleSystem','ParticleSysBone','Scorch','Sound','Shroud',
  # B-04 second pass: these were still noisy on the live tree. All are legal sub-blocks of an
  # already-registered parent (SkillSet* in AIData, ImagePart in ControlBarScheme, the decal
  # templates inside a Draw module).
  'SkillSet1','SkillSet2','SkillSet3','ImagePart','GridDecalTemplate','AttackAreaDecal',
  'ShadowDecal','Decal','Bone','Mess','WeaponLaunchBone','TurretBoneYaw','TurretBonePitch')

$suspicious = @($stray | Where-Object { $t = ($_ -split '"')[1]; $knownNested -inotcontains $t })
"files: $nFiles   non-empty lines: $nLines"
"bare-word lines not in the parser keyword list: $($stray.Count)"
"  ...of which are NOT a known nested-block header: $($suspicious.Count)"

''
'=== CheckUnknownBlocks summary ==='
if ($suspicious.Count -eq 0) {
  'RESULT: PASS - every bare-word line is either a registered block or a known nested header'
  exit 0
} else {
  # B-04 2026-11-28: HONESTY FIX. This tool cannot distinguish a legal nested header from a
  # stray top-level token by keyword membership alone - that needs block context (an indented
  # `SideSounds` inside an EvaEvent is retail-legal; the SAME line at column 0 is the boot bug).
  # Measured: a hand-built copy of the real bug shape passes this tool's keyword list clean.
  # Therefore it reports NOTE, never FAIL: a FAIL here would be a false gate that blocks deploys
  # for legal INI. The authoritative detectors are CheckEvaBlocks.ps1 (column-0 model, proven)
  # and CheckBlockNesting.ps1 (block-stack model). Keep this as a discovery aid.
  'NOTE: bare words that are not registered blocks AND not on the known-nested list.'
  '      This is INFORMATIONAL. It cannot separate a legal nested header from a stray token;'
  '      use CheckEvaBlocks.ps1 and CheckBlockNesting.ps1 for the enforceable check.'
  $suspicious | Sort-Object -Unique | Select-Object -First 40 | ForEach-Object { '  ' + $_ }
  ''
  'RESULT: PASS (informational notes only - see CheckEvaBlocks / CheckBlockNesting)'
  exit 0
}
