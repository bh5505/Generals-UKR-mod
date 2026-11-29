# gen-voice-rollout.ps1 - full unit-voice rollout for UkraineMod (B-08, 2026-11-28).
#
# Scales the proven Strilets pilot (gen-rebel-voice.ps1 / SLAVIC-VOICE-PILOT.md) to every
# voiced Ukrainian unit. Method: CLONE retail AudioEvents under new names (the engine
# DISCARDS duplicate names, GameAudio.cpp:843, and the retail events are shared with the
# enemy factions and the EVA layer), synthesise our own short radio-register English lines
# with the custom `uk-en` accent voice (English dictionary + Slavic phoneme substitutions),
# radio band-limit + soft knee + RMS match, and emit the clone AudioEvent blocks with the
# retail attributes intact.
#
# Voice file: same `uk-en` as the pilot (written into the portable espeak-ng-data below).
# Settings: speed 150 wpm, pitch 42, amplitude 175 - lines are SHORT (<= 5 words) so clips
# stay under ~2 s, answering the user's "aim SHORTER this pass".
#
# OUTPUT:
#   clips -> mod\uk\Data\Audio\Sounds\uk*.wav        (name scheme: uk<set><event><variant>)
#   INI   -> mod\uk\Data\INI\Voice\UkrVoiceRollout.ini  (clone blocks; retail attributes
#            verbatim from Voice.ini/SoundEffects.ini, ONLY name + Sounds changed)
#
# NOT touched (deliberate):
#   - StealthOn / StealthOff (SoundEffects.ini, "gsteal*") - mechanical camo mechanism SFX,
#     not voice; shared by every stealth unit of every faction.
#   - MigVoiceAirPatrol's Attack=/Decay= radio-static clips (gradio*) - mechanical.
#   - EVA (done by A-18), retail event definitions, enemy factions.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-voice-rollout.ps1
#
# ASCII only (project rule).

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir    = 'mod\uk\Data\Audio\Sounds',
  [string]$KeepDir   = 'mod\work\audio\tts\uk-en',
  [string]$Voice     = 'gmw/uk-en',
  [int]$Speed        = 150,
  [int]$Pitch        = 42,
  [int]$Amplitude    = 175,
  [double]$TargetRms = 3200.0   # retail unit-voice reference irebsea.wav = 3237
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path $OutDir)) {
  $root = Split-Path (Split-Path $PSScriptRoot) -Parent
  $root = Split-Path $root -Parent
  $OutDir  = Join-Path $root $OutDir
  $KeepDir = Join-Path $root $KeepDir
}
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir

New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

# ---------------------------------------------------------------------------
# Custom accent voice (identical to the shipped pilot voice).
# ---------------------------------------------------------------------------
$voiceText = @(
  'name ukrainian-accent-english',
  'language en',
  '',
  'tunes s1 c1 q1 e1',
  '',
  'speed 80',
  '',
  'replace 00 D d',
  'replace 00 T t',
  'replace 00 w v',
  'replace 00 V a',
  'replace 00 3: o',
  'replace 00 @2 a'
) -join "`n"
$voicePath = Join-Path $EspeakDir 'espeak-ng-data\lang\gmw\uk-en'
[System.IO.File]::WriteAllText($voicePath, $voiceText + "`n", (New-Object System.Text.UTF8Encoding($false)))

# ---------------------------------------------------------------------------
# LINES. One entry per CLONE event: eventName -> array of @(soundname, text).
# Our own plain-English radio-register text (unit-appropriate; the Shilka crew says
# what an AA crew says, not "quad cannon"). NOT retail-actor transcriptions.
#
# Sound name scheme: uk + set code + event code + variant letter.
#   w=worker mb=mob lx=Vesna-hacks bt=bombtruck ab=Abrams hj=hijacker mr=marauder
#   g=MiG pe=pilot-eject q=quadcannon(Shilka) rg=RPG s=saboteur c=scorpion/T-72
#   hm=HIMARS z=stinger-site ur=upgrade research
# ---------------------------------------------------------------------------
$lines = [ordered]@{

  # ---- Worker (shared by the 4 worker objects) -------------------------------
  'UkrWorkerVoiceSelect'            = @( 'ukwsea|Builder here.', 'ukwseb|Ready to work.' )
  'UkrWorkerVoiceMove'              = @( 'ukwmoa|Going to site.', 'ukwmob|Moving.' )
  'UkrWorkerVoiceMoveUpgraded'      = @( 'ukwmua|Quick march!' )
  'UkrWorkerVoiceFear'              = @( 'ukwfea|We must run!' )
  'UkrWorkerVoiceBuildComplete'     = @( 'ukwbca|Building complete.' )
  'UkrWorkerVoiceBuildNot'          = @( 'ukwbna|Cannot build there.' )
  'UkrWorkerVoiceClearMine'         = @( 'ukwcma|Clearing mines.' )
  'UkrWorkerVoiceCreate'            = @( 'ukwcra|Builder ready.' )
  'UkrWorkerVoiceRepair'            = @( 'ukwrea|Repairing.' )
  'UkrWorkerVoiceSupply'            = @( 'ukwsua|Collecting supplies.' )
  'UkrWorkerVoiceBuild'             = @( 'ukwbua|Building now.' )
  'UkrWorkerVoiceGarrison'          = @( 'ukwgaa|Going inside.' )
  'UkrWorkerVoiceSuppliesDepleted'  = @( 'ukwsda|Supplies are gone.' )

  # ---- Angry mob -------------------------------------------------------------
  'UkrAngryMobVoiceSelect'          = @( 'ukmsea|We are many!', 'ukmseb|The crowd is angry.' )
  'UkrAngryMobVoiceMove'            = @( 'ukmmoa|Forward!', 'ukmmob|This way!' )
  'UkrAngryMobVoiceAttack'          = @( 'ukmata|Get them!' )
  'UkrAngryMobVoiceCreate'          = @( 'ukmcra|The mob rises!' )

  # ---- Vesna (infiltrator hacks) ---------------------------------------------
  'UkrBlackLotusVoiceHackBuilding'  = @( 'uklhab|Hacking the building.' )
  'UkrBlackLotusVoiceHackVehicle'   = @( 'uklhav|Disabling the vehicle.' )
  'UkrBlackLotusVoiceHackCash'      = @( 'uklhac|Stealing the funds.' )

  # ---- Bomb truck --------------------------------------------------------------
  'UkrBombTruckVoiceSelect'         = @( 'ukbsea|Bomb truck here.', 'ukbseb|Cargo checked.' )
  'UkrBombTruckVoiceMove'           = @( 'ukbmoa|Moving the cargo.', 'ukbmob|En route.' )
  'UkrBombTruckVoiceAttack'         = @( 'ukbata|Ramming target!', 'ukbatb|Armed and ready!' )
  'UkrBombTruckVoiceCreate'         = @( 'ukbcra|Bomb truck ready.' )
  'UkrBombTruckVoiceDisguise'       = @( 'ukbdsa|Disguise engaged.' )

  # ---- Abrams -------------------------------------------------------------------
  'UkrCrusaderTankVoiceSelect'      = @( 'ukasea|Armor here.', 'ukaseb|Tank reporting.' )
  'UkrCrusaderTankVoiceMove'        = @( 'ukamoa|Rolling out.', 'ukamob|Treads moving.' )
  'UkrCrusaderTankVoiceAttack'      = @( 'ukaata|Firing main gun!', 'ukabatb|Target in sights.' )
  'UkrCrusaderTankVoiceCreate'      = @( 'ukacra|Tank ready.' )
  'UkrCrusaderTankVoiceCrush'       = @( 'ukacua|Crushing.' )

  # ---- Hijacker (trophy team) -----------------------------------------------------
  'UkrHijackerVoiceSelect'          = @( 'ukhsea|Trophy team here.', 'ukhseb|Looking for a ride.' )
  'UkrHijackerVoiceMove'            = @( 'ukhmoa|Moving quiet.', 'ukhmob|On foot.' )
  'UkrHijackerVoiceAttack'          = @( 'ukhata|Taking them down!' )
  'UkrHijackerVoiceCreate'          = @( 'ukhcra|Trophy team ready.' )
  'UkrHijackerVoiceEnter'           = @( 'ukheaa|Getting in.' )
  'UkrHijackerVoiceEnterHostile'    = @( 'ukheha|Carjacking!' )
  'UkrHijackerVoiceFear'            = @( 'ukhfea|We must run!' )
  'UkrHijackerVoiceGarrison'        = @( 'ukhgaa|Hiding inside.' )

  # ---- Marauder --------------------------------------------------------------------
  'UkrMarauderTankVoiceSelect'      = @( 'ukmrsea|Big gun ready.', 'ukmrseb|Marauder here.' )
  'UkrMarauderTankVoiceMove'        = @( 'ukmrmoa|Repositioning.', 'ukmrmob|Rolling.' )
  'UkrMarauderTankVoiceAttack'      = @( 'ukmrata|Firing main gun!' )
  'UkrMarauderTankVoiceCreate'      = @( 'ukmrcra|Marauder ready.' )
  'UkrMarauderTankVoiceCrush'       = @( 'ukmrcua|Crushing.' )
  'UkrMarauderTankVoiceSalvage'     = @( 'ukmrsaa|Salvaging parts.' )

  # ---- MiG ---------------------------------------------------------------------------
  'UkrMigVoiceSelect'               = @( 'ukgsea|MiG here.', 'ukgseb|Pilot reporting.' )
  'UkrMigVoiceMove'                 = @( 'ukgmoa|Vectoring in.', 'ukgmob|Proceeding.' )
  'UkrMigVoiceAttack'               = @( 'ukgata|Firing missiles!', 'ukgatb|Fox two!' )
  'UkrMigVoiceAttackAir'            = @( 'ukgaaa|Engaging aircraft!' )
  'UkrMigVoiceAirPatrol'            = @( 'ukgapa|On patrol.' )
  'UkrMigVoiceCreate'               = @( 'ukgcra|MiG airborne.' )

  # ---- Pilot eject (Abrams) ------------------------------------------------------------
  'UkrPilotVoiceEject'              = @( 'ukpeja|Ejecting!' )

  # ---- Quad cannon (Shilka) --------------------------------------------------------------
  'UkrQuadCannonVoiceSelect'        = @( 'ukqsea|Shilka here.', 'ukqseb|Guns ready.' )
  'UkrQuadCannonVoiceMove'          = @( 'ukqmoa|Repositioning.', 'ukqmob|Moving.' )
  'UkrQuadCannonVoiceAttack'        = @( 'ukqata|Firing!', 'ukqatb|Engaging!' )
  'UkrQuadCannonVoiceAttackAir'     = @( 'ukqaaa|Aircraft targeted!', 'ukqaab|Guns up!' )
  'UkrQuadCannonVoiceCreate'        = @( 'ukqcra|Shilka ready.' )
  'UkrQuadCannonVoiceCrush'         = @( 'ukqcua|Crushing.' )
  'UkrQuadCannonVoiceSalvage'       = @( 'ukqsaa|Salvaging parts.' )

  # ---- RPG grenadier ------------------------------------------------------------------------
  'UkrRPGTrooperVoiceSelect'        = @( 'ukrgsea|Grenadier here.', 'ukrgseb|RPG ready.' )
  'UkrRPGTrooperVoiceMove'          = @( 'ukrgmoa|Moving.', 'ukrgmob|Relocating.' )
  'UkrRPGTrooperVoiceAttack'        = @( 'ukrgata|Rocket away!', 'ukrgatb|Firing!' )
  'UkrRPGTrooperVoiceCreate'        = @( 'ukrgcra|Grenadier ready.' )
  'UkrRPGTrooperVoiceFear'          = @( 'ukrgfea|Fall back!' )
  'UkrRPGTrooperVoiceGarrison'      = @( 'ukrggaa|Going inside.' )

  # ---- Saboteur + Sokol -----------------------------------------------------------------------
  'UkrSaboteurVoiceSelect'          = @( 'ukssea|Diversant here.', 'uksseb|Silent and ready.' )
  'UkrSaboteurVoiceMove'            = @( 'uksmoa|Moving unseen.', 'uksmob|Quietly now.' )
  'UkrSaboteurVoiceAttack'          = @( 'uksata|Sabotage!', 'uksatb|Striking now.' )
  'UkrSaboteurVoiceCreate'          = @( 'ukscra|Diversant ready.' )
  'UkrSaboteurVoiceFear'            = @( 'uksfea|We must run!' )

  # ---- Scorpion / T-72 / light tank + T-72 decoy -------------------------------------------------
  'UkrScorpionTankVoiceSelect'      = @( 'ukcsea|Armor here.', 'ukcseb|Crew ready.' )
  'UkrScorpionTankVoiceMove'        = @( 'ukcmoa|Rolling out.', 'ukcmob|Moving.' )
  'UkrScorpionTankVoiceAttack'      = @( 'ukcata|Firing!', 'ukcatb|Target acquired.' )
  'UkrScorpionTankVoiceCreate'      = @( 'ukccra|Vehicle ready.' )
  'UkrScorpionTankVoiceCrush'       = @( 'ukccua|Crushing.' )

  # ---- HIMARS (ScudLauncher events) + inflatable decoy ---------------------------------------------
  'UkrScudLauncherVoiceSelect'      = @( 'ukhmsea|HIMARS here.', 'ukhmseb|Battery ready.' )
  'UkrScudLauncherVoiceMove'        = @( 'ukhmmoa|Redeploying.', 'ukhmmob|Moving.' )
  'UkrScudLauncherVoiceAttack'      = @( 'ukhmata|Rockets away!', 'ukhmatb|Firing volley!' )
  'UkrScudLauncherVoiceCreate'      = @( 'ukhmcra|HIMARS ready.' )
  'UkrScudLauncherVoiceCrush'       = @( 'ukhmcua|Crushing.' )
  'UkrScudLauncherVoiceModeHiEx'    = @( 'ukhmha|High-explosive rockets.' )
  'UkrScudLauncherVoiceModeAnthrax' = @( 'ukhmaa|Switching rocket type.' )

  # ---- Stinger site (building click) -----------------------------------------------------------------
  'UkrStingerSiteSelect'            = @( 'ukzsea|Stinger site ready.' )

  # ---- Technical (pickup) -------------------------------------------------------
  'UkrTechnicalVoiceSelect'         = @( 'uktsa|Pickup here.', 'uktsb|Gunner ready.' )
  'UkrTechnicalVoiceMove'           = @( 'uktma|Rolling.', 'uktmb|Moving out.' )
  'UkrTechnicalVoiceAttack'         = @( 'uktaa|Opening fire!', 'uktab|Suppression fire!' )
  'UkrTechnicalVoiceCreate'         = @( 'uktca|Pickup ready.' )
  'UkrTechnicalVoiceSalvage'        = @( 'uktva|Salvaging parts.' )
  'UkrTechnicalVoiceCrush'          = @( 'uktua|Crushing.' )
  'UkrTechnicalVoiceUnload'         = @( 'uktla|Disembarking.' )

  # ---- F-16 fighter (parallel-agent unit, re-pointed to these clones) -----------
  'UkrRaptorVoiceSelect'            = @( 'ukfsea|F-16 here.', 'ukfseb|Pilot ready.' )
  'UkrRaptorVoiceMove'              = @( 'ukfmoa|Vectoring.', 'ukfmob|Proceeding.' )
  'UkrRaptorVoiceAttack'            = @( 'ukfata|Missiles away!', 'ukfatb|Fox two!' )
  'UkrRaptorVoiceAttackAir'         = @( 'ukfaaa|Bogey engaged!' )
  'UkrRaptorVoiceAirPatrol'         = @( 'ukfapa|On patrol.' )
  'UkrRaptorVoiceCreate'            = @( 'ukfcra|F-16 airborne.' )
  'UkrRaptorVoiceLowFuel'           = @( 'ukflfa|Fuel low.' )

  # ---- Upgrade research sounds (our overlay Upgrade placeholders) -------------------------------------
  'UkrScorpionTankVoiceUpgradeRocket' = @( 'ukura|Armour-piercing shells loaded.' )
  'UkrRadarVanVoiceUpgradeRadarScan'  = @( 'ukurb|Counter-battery systems online.' )
}

# ---------------------------------------------------------------------------
# PER-SET VOICE PROFILE  (added 2026-11-29, round 6)
#
# WHY: every clip was rendered with one pitch (-p 42), one speed (150) and one
# loudness (RMS 3200). Measured consequence: loudness spread across all 98 sets
# is 1.004x, i.e. every bark arrives at exactly the same level, so a fear
# scream is as loud as a calm acknowledgement. That is the second-most quoted
# defect after byte duplication, and it is a *mixing* fact, not a voice fact -
# which means it is fixable without a new voice.
#
# This table gives each SET its own register, pace and level. Values are
# deliberately spread so that:
#   - armoured crews sit LOW and SLOW and LOUD (0.72..0.80 pitch, 132..140 wpm)
#   - light/recon crews sit HIGH and FAST and QUIETER (1.16..1.28, 160..170)
#   - infantry sits mid; workers sit thin and quick; supports sit neutral
# It is still ONE narrator behind the accent, so this narrows the gap but does
# NOT close it (see the report). It removes the "same voice, same level twice"
# tell that a listener notices immediately.
#
# Keys are set codes derived from the event name ($evt -replace '^Ukr',''
# -replace 'Voice.*$',''). Pitch multiplier is applied to the base 42;
# speed multiplier to 150; gain multiplier to the base RMS.
# ---------------------------------------------------------------------------
$profiles = @{
  # armoured: low, slow, heavy
  'CrusaderTank'   = @{ P = 0.74; S = 0.90; G = 1.16; Lev = 'armour' }
  'MarauderTank'   = @{ P = 0.78; S = 0.88; G = 1.20; Lev = 'armour' }
  'ScorpionTank'   = @{ P = 0.80; S = 0.92; G = 1.14; Lev = 'armour' }
  'QuadCannon'     = @{ P = 0.83; S = 0.94; G = 1.10; Lev = 'armour' }
  'ScudLauncher'   = @{ P = 0.86; S = 0.93; G = 1.08; Lev = 'armour' }
  'BombTruck'      = @{ P = 0.90; S = 0.96; G = 1.06; Lev = 'armour' }
  # aircrew: clipped, quick, higher, mid level
  'Mig'            = @{ P = 1.14; S = 1.10; G = 0.94; Lev = 'air' }
  'Raptor'         = @{ P = 1.18; S = 1.08; G = 0.92; Lev = 'air' }
  'Pilot'          = @{ P = 1.12; S = 1.12; G = 0.96; Lev = 'air' }
  # light / recon / civilian-flavoured: thin, fast, quiet
  'Technical'      = @{ P = 1.26; S = 1.14; G = 0.86; Lev = 'light' }
  'Hijacker'       = @{ P = 1.22; S = 1.12; G = 0.88; Lev = 'light' }
  'Saboteur'       = @{ P = 1.28; S = 1.06; G = 0.84; Lev = 'light' }
  'AngryMob'       = @{ P = 1.20; S = 1.16; G = 0.90; Lev = 'light' }
  # infantry: mid, ordinary
  'RPGTrooper'     = @{ P = 1.02; S = 1.00; G = 1.00; Lev = 'inf' }
  'Worker'         = @{ P = 1.08; S = 1.10; G = 0.92; Lev = 'inf' }
  'Rebel'          = @{ P = 1.00; S = 1.00; G = 1.00; Lev = 'inf' }
  'Volunteer'      = @{ P = 1.04; S = 1.04; G = 0.98; Lev = 'inf' }
  # supports
  'StingerSite'    = @{ P = 0.94; S = 0.98; G = 1.02; Lev = 'sup' }
  'RadarVan'       = @{ P = 0.92; S = 0.96; G = 1.00; Lev = 'sup' }
  'BlackLotus'     = @{ P = 1.16; S = 1.02; G = 0.90; Lev = 'sup' }
  'Marauder'       = @{ P = 0.88; S = 0.98; G = 1.02; Lev = 'sup' }
}

function Get-Profile([string]$evt) {
  $code = ($evt -replace '^Ukr', '') -replace 'Voice.*$', ''
  if ($profiles.ContainsKey($code)) { return $profiles[$code] }
  return @{ P = 1.0; S = 1.0; G = 1.0; Lev = 'default' }
}

# Per-EMOTION level shaping, applied on top of the set profile. An
# acknowledgement and a death scream must not arrive at the same level.
function Get-EmotionGain([string]$evt) {
  if ($evt -match 'VoiceFear$')      { return 1.22 }
  if ($evt -match 'VoiceAttackAir$') { return 1.10 }
  if ($evt -match 'VoiceAttack$')    { return 1.08 }
  if ($evt -match 'VoiceCrush$')     { return 1.06 }
  if ($evt -match 'VoiceLowFuel$')   { return 0.92 }
  if ($evt -match 'VoiceSelect$')    { return 0.96 }
  if ($evt -match 'VoiceTaskComplete$') { return 0.90 }
  return 1.0
}

# ---------------------------------------------------------------------------
# RBJ biquad section (unchanged from the pilot).
# ---------------------------------------------------------------------------
function Apply-Biquad([double[]]$x, [double[]]$b, [double[]]$a) {
  $n = $x.Length
  $y = New-Object 'double[]' $n
  $x1 = 0.0; $x2 = 0.0; $y1 = 0.0; $y2 = 0.0
  for ($i = 0; $i -lt $n; $i++) {
    $xi = $x[$i]
    $yi = $b[0]*$xi + $b[1]*$x1 + $b[2]*$x2 - $a[1]*$y1 - $a[2]*$y2
    $x2 = $x1; $x1 = $xi; $y2 = $y1; $y1 = $yi
    $y[$i] = $yi
  }
  return ,$y
}

function Band-Limit([double[]]$x, [int]$rate) {
  $q  = [Math]::Sqrt(2.0) / 2.0
  for ($pass = 0; $pass -lt 2; $pass++) {
    $w0 = 2.0 * [Math]::PI * 300.0 / $rate
    $cw = [Math]::Cos($w0); $sw = [Math]::Sin($w0)
    $alpha = $sw / (2.0 * $q)
    $a0 = 1.0 + $alpha
    $c0 = ((1.0 + $cw) * 0.5) / $a0
    $c1 = (-(1.0 + $cw)) / $a0
    $c2 = ((1.0 + $cw) * 0.5) / $a0
    $a1 = (-2.0 * $cw) / $a0
    $a2 = (1.0 - $alpha) / $a0
    $x = Apply-Biquad $x ([double[]]@($c0, $c1, $c2)) ([double[]]@(1.0, $a1, $a2))
  }
  for ($pass = 0; $pass -lt 2; $pass++) {
    $w0 = 2.0 * [Math]::PI * 3400.0 / $rate
    $cw = [Math]::Cos($w0); $sw = [Math]::Sin($w0)
    $alpha = $sw / (2.0 * $q)
    $a0 = 1.0 + $alpha
    $c0 = ((1.0 - $cw) * 0.5) / $a0
    $c1 = (1.0 - $cw) / $a0
    $c2 = ((1.0 - $cw) * 0.5) / $a0
    $a1 = (-2.0 * $cw) / $a0
    $a2 = (1.0 - $alpha) / $a0
    $x = Apply-Biquad $x ([double[]]@($c0, $c1, $c2)) ([double[]]@(1.0, $a1, $a2))
  }
  return ,$x
}

function ConvertTo-PilotClip([string]$wavPath, [string]$destPath, [double]$RmsTarget = 3200.0) {
  $b = [System.IO.File]::ReadAllBytes($wavPath)
  $dataOff = -1; $dataLen = 0
  for ($i = 12; $i -lt $b.Length - 8; $i++) {
    if ($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61) {
      $dataOff = $i + 8; $dataLen = [BitConverter]::ToUInt32($b, $i+4); break
    }
  }
  if ($dataOff -lt 0) { throw "no data chunk in $wavPath" }
  $n = [int]([uint32]$dataLen / 2)
  $x = New-Object 'double[]' $n
  for ($j = 0; $j -lt $n; $j++) { $x[$j] = [BitConverter]::ToInt16($b, $dataOff + $j*2) }

  $x = Band-Limit $x 22050
  $esum = 0.0
  for ($j = 0; $j -lt $n; $j++) { $esum += $x[$j] * $x[$j] }
  $rms = [Math]::Sqrt($esum / [Math]::Max(1, $n))
  if ($rms -lt 1.0) { throw "clip is silent after filtering: $wavPath" }
  $gain = $RmsTarget / $rms
  if ($gain -gt 8.0) { $gain = 8.0 }

  $out = New-Object 'int16[]' $n
  for ($j = 0; $j -lt $n; $j++) {
    $v = $x[$j] * $gain
    $a = [Math]::Abs($v)
    if ($a -gt 30000.0) {
      $a = 30000.0 + ($a - 30000.0) * 0.25
      if ($a -gt 32000.0) { $a = 32000.0 }
      $v = [Math]::Sign($v) * $a
    }
    if ($v -gt 32000) { $v = 32000 } elseif ($v -lt -32000) { $v = -32000 }
    $out[$j] = [int16][Math]::Round($v)
  }

  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('RIFF'))
  $bw.Write([uint32](36 + $n*2))
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('WAVE'))
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('fmt '))
  $bw.Write([uint32]16)
  $bw.Write([uint16]1); $bw.Write([uint16]1)
  $bw.Write([uint32]22050); $bw.Write([uint32]44100)
  $bw.Write([uint16]2); $bw.Write([uint16]16)
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('data'))
  $bw.Write([uint32]($n*2))
  $bytes = New-Object 'byte[]' ($n*2)
  [Buffer]::BlockCopy($out, 0, $bytes, 0, $n*2)
  $bw.Write($bytes)
  $bw.Flush()
  [System.IO.File]::WriteAllBytes($destPath, $ms.ToArray())
  $bw.Close()
}

# ---------------------------------------------------------------------------
# Retail attribute extraction (from the file extract-events.ps1 wrote).
# ---------------------------------------------------------------------------
$retail = @{}   # event -> @{ Type; File; Attrs = string[] (without Sounds) ; Sounds }
$curEvent = $null
foreach ($raw in [System.IO.File]::ReadAllLines("$env:TEMP\opencode\event-attrs.txt")) {
  if ($raw -match '^EVENT\t(\S+)\t(\S+)\t(\S+)') {
    $curEvent = $Matches[1]
    $retail[$curEvent] = @{ Type=$Matches[2]; File=$Matches[3]; Attrs=New-Object System.Collections.Generic.List[string]; Sounds='' }
  }
  elseif ($raw -match '^ATTR\t(.*)$') {
    $line = $Matches[1]
    if ($line -match '^\s*Sounds\s*=\s*(.*?)\s*$') {
      $retail[$curEvent].Sounds = $Matches[1]
    } else {
      $retail[$curEvent].Attrs.Add($line)
    }
  }
}
"retail events parsed: $($retail.Count)"

# ---------------------------------------------------------------------------
# Synthesis + clone INI generation.
# ---------------------------------------------------------------------------
$tmpTxt = Join-Path $KeepDir '_line.txt'
$tmpWav = Join-Path $KeepDir '_tmp.wav'
$tBase = New-Object System.Text.StringBuilder   # provenance
$ini   = New-Object System.Text.StringBuilder   # UkrVoiceRollout.ini

[void]$ini.AppendLine('; UkrVoiceRollout.ini - cloned unit voice events, full rollout (B-08, 2026-11-28).')
[void]$ini.AppendLine(';')
[void]$ini.AppendLine('; Additive clones of retail AudioEvents for OUR units only. The engine DISCARDS')
[void]$ini.AppendLine('; duplicate AudioEvent names (GameAudio.cpp:843-853), so retail events were NOT')
[void]$ini.AppendLine('; redefined - and they are shared with the enemy factions and the EVA layer anyway.')
[void]$ini.AppendLine('; Blocks are copied verbatim from retail Voice.ini / SoundEffects.ini with ONLY the')
[void]$ini.AppendLine('; event name prefixed (Ukr) and the Sounds list replaced by our espeak-ng clips.')
[void]$ini.AppendLine('; StealthOn/StealthOff deliberately NOT cloned: mechanical camo SFX, not voice.')
[void]$ini.AppendLine('; Regenerate with: mod\work\audio\gen-voice-rollout.ps1')
[void]$ini.AppendLine('')

$made = 0; $fail = 0
foreach ($evt in $lines.Keys) {
  $entries = $lines[$evt]   # each entry is 'sound|text'
  $soundNames = @()
  $prof  = Get-Profile $evt
  $emo   = Get-EmotionGain $evt
  $pThis = [int][Math]::Round($Pitch * $prof.P)
  $sThis = [int][Math]::Round($Speed * $prof.S)
  $rThis = $TargetRms * $prof.G * $emo
  if ($pThis -lt 12) { $pThis = 12 }
  if ($pThis -gt 90) { $pThis = 90 }
  if ($sThis -lt 90) { $sThis = 90 }
  if ($sThis -gt 240) { $sThis = 240 }
  foreach ($e in $entries) {
    $parts = ([string]$e).Split('|', 2)
    $sound = $parts[0]
    $text  = $parts[1]
    if ($sound -notmatch '^[a-z0-9]{4,12}$') { throw "bad sound name for $evt : '$sound'" }
    if ([string]::IsNullOrEmpty($text)) { throw "empty text for $evt / $sound" }
    $dest = Join-Path $OutDir ($sound + '.wav')

    [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
    & $exe -v $Voice -s $sThis -p $pThis -a $Amplitude -f $tmpTxt -w $tmpWav 2>&1 | Out-Null
    if (-not (Test-Path $tmpWav)) { Write-Host ("FAILED synth {0}" -f $sound); $fail++; continue }

    ConvertTo-PilotClip $tmpWav $dest $rThis
    Remove-Item $tmpWav -ErrorAction SilentlyContinue

    $b2 = [System.IO.File]::ReadAllBytes($dest)
    $codec = [BitConverter]::ToUInt16($b2, 20)
    $ch    = [BitConverter]::ToUInt16($b2, 22)
    $rate  = [BitConverter]::ToUInt32($b2, 24)
    $bits  = [BitConverter]::ToUInt16($b2, 34)
    if ($codec -ne 1 -or $ch -ne 1 -or $rate -ne 22050 -or $bits -ne 16) {
      Write-Host ("FORMAT FAIL {0}" -f $sound); $fail++; continue
    }
    $dataN = [int]([BitConverter]::ToUInt32($b2, 40) / 2)
    $sum = 0.0
    for ($j = 0; $j -lt $dataN; $j++) { $v = [BitConverter]::ToInt16($b2, 44 + $j*2); $sum += [double]$v*$v }
    $rms = [Math]::Round([Math]::Sqrt($sum / [Math]::Max(1, $dataN)), 0)
    Write-Host ("{0}  {1}s RMS={2}" -f $sound, [Math]::Round($dataN/22050.0,2), $rms)
    [void]$tBase.AppendLine(('{0}`t{1}`t{2}' -f $sound, $evt, $text))
    $soundNames += $sound
    $made++
  }

  # ---- clone AudioEvent block from retail attributes ----
  $retailName = $evt -replace '^Ukr', ''
  $r = $retail[$retailName]
  if (-not $r) { Write-Host ("NO RETAIL ATTRS {0}" -f $retailName); $fail++; continue }
  [void]$ini.AppendLine("AudioEvent $evt")
  [void]$ini.AppendLine(('  Sounds = {0}' -f (($soundNames | Select-Object -Unique) -join ' ')))
  foreach ($a in $r.Attrs) { [void]$ini.AppendLine($a) }
  [void]$ini.AppendLine('End')
  [void]$ini.AppendLine('')
}

[System.IO.File]::WriteAllText((Join-Path $KeepDir 'rollout-lines.tsv'), ($tBase.ToString() -replace '`t', "`t"), (New-Object System.Text.UTF8Encoding($false)))
$dataDir = Split-Path (Split-Path $OutDir -Parent) -Parent   # ...\mod\uk\Data
$iniPath = Join-Path (Join-Path $dataDir 'INI\Voice') 'UkrVoiceRollout.ini'
[System.IO.File]::WriteAllText($iniPath, $ini.ToString(), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ("Generated {0} clips ({1} failures) -> {2}" -f $made, $fail, $OutDir)
Write-Host ("Clone blocks written -> {0}" -f $iniPath)
Write-Host ("Voice={0} speed={1} pitch={2} amplitude={3} | band-limit 300-3400 Hz + RMS {4}" -f $Voice, $Speed, $Pitch, $Amplitude, $TargetRms)
