# gen-eva-english.ps1 - replace the espeak-ng Ukrainian EVA clips with English ones.
#
# WHY: the user said the Ukrainian espeak clips are unintelligible ("sounds like a
# robot") and asked for English with a non-native accent instead. A-18, 2026-11-27.
#
# VOICE: espeak-ng ships no "Ukrainian-accented English" voice, so we use the `en`
# voice (RP) with the same clipped-radio parameters B-07 used for the Ukrainian
# set (speed 150 wpm, pitch 42 -> kept, amplitude 175). The radio treatment below
# (band-limit + soft knee + RMS match) is what makes espeak read as "radio net",
# not "robot" - DESIGN.md section 6. A true accent needs a custom voice file.
#
# BAND-LIMITING (new - B-07 shipped the raw espeak output, verified byte-identical
# to mod\work\audio\tts\uk\): 4th-order-ish chain of 2 cascaded RBJ biquads per
# band, 300 Hz high-pass and 3400 Hz low-pass at 22050 Hz, per DESIGN.md section 6
# ("band-limited (300-3400 Hz), light compression, no reverb"). This also removes
# the DC offset espeak leaves (measured +48 on EvaUkr_UnitLost.wav).
#
# LEVELS: matched to the base clip egunitl.wav extracted from the retail
# SpeechEnglish.big (RMS 5343 / 0.163 FS, peak 0.988 FS). Target RMS 5300,
# soft knee above 30000, hard ceiling 32000.
#
# OUTPUT FORMAT - must match the game exactly:
#   RIFF/WAVE, PCM (codec 0x0001), 1 channel, 22050 Hz, 16 bit.
#   Same filenames as shipped: EvaUkr_<EventName>.wav (DialogEvent names and
#   EvaUkrainian.ini are untouched - they stay valid, only the WAV bytes change).
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-eva-english.ps1
#
# ASCII only (project rule).

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir    = 'mod\uk\Data\Audio\Speech\English',
  [string]$KeepDir   = 'mod\work\audio\tts\en',
  [string]$TextOut   = 'mod\work\audio\tts\en-lines.txt',
  [string]$Voice     = 'en',
  [int]$Speed        = 150,   # words/min; same clipped-radio pace as the Ukrainian set
  [int]$Pitch        = 42,    # 0-99; lower = calmer duty officer
  [int]$Amplitude    = 175,
  [double]$TargetRms = 5300.0  # egunitl.wav measures 5343 RMS
)
$ErrorActionPreference = 'Stop'

# Resolve script-relative paths when run from the project root.
if (-not (Test-Path $OutDir)) {
  $root = Split-Path (Split-Path $PSScriptRoot) -Parent   # mod\work
  $root = Split-Path $root -Parent                        # project root
  $OutDir  = Join-Path $root $OutDir
  $KeepDir = Join-Path $root $KeepDir
  $TextOut = Join-Path $root $TextOut
}

$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir

# ---------------------------------------------------------------------------
# English EVA lines. Plain, short, radio-register. NOT the retail American EVA
# text - new lines that say the same thing in plain English. One entry per
# shipped DialogEvent (the 37 EvaUkr_* names).
# ---------------------------------------------------------------------------
$lines = [ordered]@{
  'LowPower'                                = 'Low power.'
  'InsufficientFunds'                       = 'Insufficient funds.'
  'UnitLost'                                = 'Unit lost.'
  'BuildingLost'                            = 'Building lost.'
  'BaseUnderAttack'                         = 'Base under attack.'
  'AllyUnderAttack'                         = 'Ally under attack.'
  'BeaconDetected'                          = 'Beacon detected.'
  'GeneralLevelUp'                          = 'New rank achieved.'
  'UpgradeComplete'                         = 'Upgrade complete.'
  'CashStolen'                              = 'Funds stolen.'
  'VehicleStolen'                           = 'Vehicle stolen.'
  'BuildingStolen'                          = 'Building captured.'
  'BuildingBeingStolen'                     = 'Building being captured.'
  'BuildingSabotaged'                       = 'Building sabotaged.'

  'SuperweaponDetected_Enemy_Nuke'          = 'Enemy nuclear missile detected.'
  'SuperweaponDetected_Enemy_ParticleCannon' = 'Enemy particle cannon detected.'
  'SuperweaponDetected_Enemy_ScudStorm'     = 'Enemy superweapon detected.'

  'SuperweaponLaunched_Own_Nuke'            = 'Our nuclear missile is away.'
  'SuperweaponLaunched_Own_ParticleCannon'  = 'Our particle cannon has fired.'
  'SuperweaponLaunched_Own_ScudStorm'       = 'Our himars is away.'

  'SuperweaponLaunched_Ally_Nuke'           = 'Ally launched nuclear missile.'
  'SuperweaponLaunched_Ally_ParticleCannon' = 'Ally particle cannon fired.'
  'SuperweaponLaunched_Ally_ScudStorm'      = 'Ally superweapon launched.'

  'SuperweaponLaunched_Enemy_Nuke'          = 'Enemy nuclear missile in the air.'
  'SuperweaponLaunched_Enemy_ParticleCannon' = 'Enemy particle cannon firing.'
  'SuperweaponLaunched_Enemy_ScudStorm'     = 'Enemy superweapon launched.'

  'SuperweaponReady_Own_Nuke'               = 'Nuclear missile ready.'
  'SuperweaponReady_Own_ParticleCannon'     = 'Particle cannon ready.'
  'SuperweaponReady_Own_ScudStorm'          = 'Himars ready.'

  'EnemyBlackLotusDetected'                 = 'Enemy infiltrator detected.'
  'EnemyJarmenKellDetected'                 = 'Enemy sniper detected.'
  'EnemyColonelBurtonDetected'              = 'Enemy commando detected.'

  'OwnBlackLotusDetected'                   = 'Our agent is compromised.'
  'OwnJarmenKellDetected'                   = 'Our sniper is compromised.'
  'OwnColonelBurtonDetected'                = 'Our commando is compromised.'

  'SuperweaponLaunched_Enemy_Sneak_Attack'  = 'Enemy attack from behind.'
  'SuperweaponLaunched_Enemy_GPS_Scrambler' = 'Enemy jamming our radar.'
}

# ---------------------------------------------------------------------------
# RBJ biquad section. Applies one biquad over an int16-extracted double array.
# ---------------------------------------------------------------------------
function Apply-Biquad([double[]]$x, [double[]]$b, [double[]]$a) {
  $n = $x.Length
  $y = New-Object 'double[]' $n
  $x1 = 0.0; $x2 = 0.0; $y1 = 0.0; $y2 = 0.0   # direct form 1
  for ($i = 0; $i -lt $n; $i++) {
    $xi = $x[$i]
    $yi = $b[0]*$xi + $b[1]*$x1 + $b[2]*$x2 - $a[1]*$y1 - $a[2]*$y2
    $x2 = $x1; $x1 = $xi; $y2 = $y1; $y1 = $yi
    $y[$i] = $yi
  }
  return ,$y
}

function Band-Limit([double[]]$x, [int]$rate) {
  # 300 Hz high-pass x2 and 3400 Hz low-pass x2 (RBJ cookbook, Butterworth Q).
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
    $hpB = [double[]]@($c0, $c1, $c2)
    $hpA = [double[]]@(1.0, $a1, $a2)
    $x = Apply-Biquad $x $hpB $hpA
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
    $lpB = [double[]]@($c0, $c1, $c2)
    $lpA = [double[]]@(1.0, $a1, $a2)
    $x = Apply-Biquad $x $lpB $lpA
  }
  return ,$x
}

function ConvertTo-EvaClip([string]$wavPath, [string]$destPath) {
  $b = [System.IO.File]::ReadAllBytes($wavPath)
  # locate the data chunk (espeak emits canonical 44-byte header, but search anyway)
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

  # radio chain: band-limit, then RMS-match
  $x = Band-Limit $x 22050
  $esum = 0.0
  for ($j = 0; $j -lt $n; $j++) { $esum += $x[$j] * $x[$j] }
  $rms = [Math]::Sqrt($esum / [Math]::Max(1, $n))
  if ($rms -lt 1.0) { throw "clip is silent after filtering: $wavPath" }
  $gain = $TargetRms / $rms
  if ($gain -gt 8.0) { $gain = 8.0 }   # sanity cap

  $out = New-Object 'int16[]' $n
  for ($j = 0; $j -lt $n; $j++) {
    $v = $x[$j] * $gain
    $a = [Math]::Abs($v)
    if ($a -gt 30000.0) {                       # soft knee, then ceiling
      $a = 30000.0 + ($a - 30000.0) * 0.25
      if ($a -gt 32000.0) { $a = 32000.0 }
      $v = [Math]::Sign($v) * $a
    }
    if ($v -gt 32000) { $v = 32000 } elseif ($v -lt -32000) { $v = -32000 }
    $out[$j] = [int16][Math]::Round($v)
  }

  # canonical 44-byte WAV header
  $ms = New-Object System.IO.MemoryStream
  $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('RIFF'))
  $bw.Write([uint32](36 + $n*2))
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('WAVE'))
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('fmt '))
  $bw.Write([uint32]16)
  $bw.Write([uint16]1)        # PCM
  $bw.Write([uint16]1)        # mono
  $bw.Write([uint32]22050)
  $bw.Write([uint32]44100)    # byte rate
  $bw.Write([uint16]2)        # block align
  $bw.Write([uint16]16)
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
New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null
$tmpTxt = Join-Path $KeepDir '_line.txt'
$tmpWav = Join-Path $KeepDir '_tmp.wav'

# text provenance file: one "Name<TAB>text" per line
$tb = New-Object System.Text.StringBuilder

$made = 0; $fail = 0
foreach ($k in $lines.Keys) {
  $text = $lines[$k]
  $name = 'EvaUkr_' + $k
  $dest = Join-Path $OutDir ($name + '.wav')
  $keep = Join-Path $KeepDir ($name + '.wav')

  [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
  & $exe -v $Voice -s $Speed -p $Pitch -a $Amplitude -f $tmpTxt -w $tmpWav 2>&1 | Out-Null
  if (-not (Test-Path $tmpWav)) { Write-Host ("FAILED synth {0}" -f $name); $fail++; continue }

  ConvertTo-EvaClip $tmpWav $keep
  Copy-Item $keep $dest -Force
  Remove-Item $tmpWav -ErrorAction SilentlyContinue
  [void]$tb.AppendLine(('{0}`t{1}' -f $name, $text))
  $made++
}
[System.IO.File]::WriteAllText($TextOut, ($tb.ToString() -replace '`t', "`t"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ("Generated {0} clips ({1} failures) -> {2}" -f $made, $fail, $OutDir)
Write-Host ("Voice={0} speed={1} pitch={2} amplitude={3} | band-limit 300-3400 Hz + RMS {4}" -f $Voice, $Speed, $Pitch, $Amplitude, $TargetRms)
