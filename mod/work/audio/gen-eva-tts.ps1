# gen-eva-tts.ps1 - synthesise Ukrainian EVA lines with espeak-ng.
#
# WHY ESPEAK-NG AND NOT PIPER:
#   Piper's Ukrainian voices are clones of named real people - the model card for
#   `oleksa` literally reads "The voice of: https://twitter.com/CHOBUDA"
#   (verified from egorsmkv/ukrainian-tts-datasets/oleksa/README.md). The brief
#   forbids cloning a real person, so those models are off limits regardless of
#   their Apache-2.0 licence.
#   espeak-ng's `uk` voice is formant synthesis: no recordings, no donor, no
#   consent question. It sounds robotic - which is why we band-limit it to sound
#   like a radio net rather than a person (see DESIGN.md section 6).
#
# OUTPUT FORMAT - must match the game exactly:
#   RIFF/WAVE, PCM (codec 0x0001), 1 channel, 22050 Hz, 16 bit.
#   Verified by byte-inspection of base clips (egunitl.wav etc all match).
#   espeak-ng emits exactly this with -w at the default 22050 rate.
#
# WHAT IT PRODUCES:
#   mod\work\audio\tts\uk\*.wav  - one clip per EVA event
#   mod\work\audio\tts\EvaUkrainian.ini - DialogEvent definitions naming them
#
# The DialogEvent names are NEW (`EvaUkr_*`), so they cannot collide with the
# base `EvaGLA_*` / `EvaUSA_*` events. Then the only remaining step is to point
# our SideSounds at the EvaUkr_* names in Data\INI\Eva.ini - which gen-eva.ps1
# can do by swapping the sound name prefix.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-eva-tts.ps1
#
# ASCII only (project rule). Cyrillic text is supplied via [char] codepoints so
# this file stays 7-bit clean.

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir    = 'mod\work\audio\tts',
  [int]$Speed        = 150,   # words/min; 150 is clipped-radio pace
  [int]$Pitch        = 42,    # 0-99; lower = calmer, less sing-song
  [int]$Amplitude    = 175
)
$ErrorActionPreference = 'Stop'

$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe (see DESIGN.md for the download/extract step)" }
$env:ESPEAK_DATA_PATH = $EspeakDir

# ---------------------------------------------------------------------------
# Ukrainian EVA lines. Written with \uXXXX escapes via [char] to keep the file
# ASCII. Each entry: base EVA event -> Ukrainian text.
# Register: dry duty officer. No drama, no shouting - a radio net, not a trailer.
# ---------------------------------------------------------------------------
$U = {
  param($s)
  # Decode "\u0410" style escapes into a real string.
  [regex]::Replace($s, '\\u([0-9A-Fa-f]{4})', { param($m) [string][char][Convert]::ToInt32($m.Groups[1].Value,16) })
}

$lines = [ordered]@{
  # event suffix        Ukrainian text (\u escapes)
  'LowPower'          = '\u041c\u0430\u043b\u043e \u0435\u043d\u0435\u0440\u0433\u0456\u0457'                                  # Мало енергії
  'InsufficientFunds' = '\u041d\u0435\u0434\u043e\u0441\u0442\u0430\u0442\u043d\u044c\u043e \u043a\u043e\u0448\u0442\u0456\u0432'  # Недостатньо коштів
  'UnitLost'          = '\u0412\u0442\u0440\u0430\u0447\u0435\u043d\u043e \u043f\u0456\u0434\u0440\u043e\u0437\u0434\u0456\u043b' # Втрачено підрозділ
  'BuildingLost'      = '\u0412\u0442\u0440\u0430\u0447\u0435\u043d\u043e \u0431\u0443\u0434\u0456\u0432\u043b\u044e'            # Втрачено будівлю
  'BaseUnderAttack'   = '\u0411\u0430\u0437\u0430 \u043f\u0456\u0434 \u0430\u0442\u0430\u043a\u043e\u044e'                        # База під атакою
  'AllyUnderAttack'   = '\u0421\u043e\u044e\u0437\u043d\u0438\u043a \u043f\u0456\u0434 \u0430\u0442\u0430\u043a\u043e\u044e'      # Союзник під атакою
  'BeaconDetected'    = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u043c\u0430\u044f\u043a'                               # Виявлено маяк
  'GeneralLevelUp'    = '\u041d\u043e\u0432\u0438\u0439 \u0440\u0456\u0432\u0435\u043d\u044c'                                    # Новий рівень
  'UpgradeComplete'   = '\u041f\u043e\u043a\u0440\u0430\u0449\u0435\u043d\u043d\u044f \u0433\u043e\u0442\u043e\u0432\u0435'        # Покращення готове
  'CashStolen'        = '\u041d\u0430\u0448\u0456 \u043a\u043e\u0448\u0442\u0438 \u0432\u0438\u043a\u0440\u0430\u0434\u0435\u043d\u043e' # Наші кошти викрадено
  'VehicleStolen'     = '\u0422\u0435\u0445\u043d\u0456\u043a\u0443 \u0432\u0438\u043a\u0440\u0430\u0434\u0435\u043d\u043e'       # Техніку викрадено
  'BuildingStolen'    = '\u0411\u0443\u0434\u0456\u0432\u043b\u044e \u0437\u0430\u0445\u043e\u043f\u043b\u0435\u043d\u043e'       # Будівлю захоплено
  'BuildingBeingStolen' = '\u041d\u0430\u0448\u0443 \u0431\u0443\u0434\u0456\u0432\u043b\u044e \u0437\u0430\u0445\u043e\u043f\u043b\u044e\u044e\u0442\u044c' # Нашу будівлю захоплюють
  'BuildingSabotaged' = '\u0411\u0443\u0434\u0456\u0432\u043b\u044e \u043f\u043e\u0448\u043a\u043e\u0434\u0436\u0435\u043d\u043e' # Будівлю пошкоджено

  # Superweapon: detected (enemy) - three classes
  'SuperweaponDetected_Enemy_Nuke'           = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u044f\u0434\u0435\u0440\u043d\u0443 \u0437\u0431\u0440\u043e\u044e'   # Виявлено ядерну зброю
  'SuperweaponDetected_Enemy_ParticleCannon' = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u0447\u0430\u0441\u0442\u0438\u043d\u043a\u043e\u0432\u0443 \u0433\u0430\u0440\u043c\u0430\u0442\u0443' # Виявлено частинкову гармату
  'SuperweaponDetected_Enemy_ScudStorm'      = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u0440\u0430\u043a\u0435\u0442\u043d\u0438\u0439 \u0443\u0434\u0430\u0440'  # Виявлено ракетний удар

  # Launched - own
  'SuperweaponLaunched_Own_Nuke'             = '\u041d\u0430\u0448 \u044f\u0434\u0435\u0440\u043d\u0438\u0439 \u0443\u0434\u0430\u0440 \u043f\u0443\u0449\u0435\u043d\u043e'   # Наш ядерний удар пущено
  'SuperweaponLaunched_Own_ParticleCannon'   = '\u041d\u0430\u0448\u0430 \u0433\u0430\u0440\u043c\u0430\u0442\u0430 \u043f\u0443\u0449\u0435\u043d\u0430'             # Наша гармата пущена
  'SuperweaponLaunched_Own_ScudStorm'        = '\u041d\u0430\u0448 \u0443\u0434\u0430\u0440 \u043f\u0443\u0449\u0435\u043d\u043e'                                 # Наш удар пущено

  # Launched - ally
  'SuperweaponLaunched_Ally_Nuke'            = '\u0421\u043e\u044e\u0437\u043d\u0438\u0439 \u044f\u0434\u0435\u0440\u043d\u0438\u0439 \u0443\u0434\u0430\u0440 \u043f\u0443\u0449\u0435\u043d\u043e' # Союзний ядерний удар пущено
  'SuperweaponLaunched_Ally_ParticleCannon'  = '\u0421\u043e\u044e\u0437\u043d\u0430 \u0433\u0430\u0440\u043c\u0430\u0442\u0430 \u043f\u0443\u0449\u0435\u043d\u0430'             # Союзна гармата пущена
  'SuperweaponLaunched_Ally_ScudStorm'       = '\u0421\u043e\u044e\u0437\u043d\u0438\u0439 \u0443\u0434\u0430\u0440 \u043f\u0443\u0449\u0435\u043d\u043e'                 # Союзний удар пущено

  # Launched - enemy
  'SuperweaponLaunched_Enemy_Nuke'           = '\u042f\u0434\u0435\u0440\u043d\u0438\u0439 \u0443\u0434\u0430\u0440 \u0443 \u043f\u043e\u0432\u0456\u0442\u0440\u0456'    # Ядерний удар у повітрі
  'SuperweaponLaunched_Enemy_ParticleCannon' = '\u0412\u043e\u0440\u043e\u0436\u0430 \u0433\u0430\u0440\u043c\u0430\u0442\u0430 \u0443 \u043f\u043e\u0432\u0456\u0442\u0440\u0456' # Ворожа гармата у повітрі
  'SuperweaponLaunched_Enemy_ScudStorm'      = '\u0412\u043e\u0440\u043e\u0436\u0438\u0439 \u0443\u0434\u0430\u0440 \u0443 \u043f\u043e\u0432\u0456\u0442\u0440\u0456' # Ворожий удар у повітрі

  # Ready - own
  'SuperweaponReady_Own_Nuke'                = '\u042f\u0434\u0435\u0440\u043d\u0430 \u0437\u0431\u0440\u043e\u044f \u0433\u043e\u0442\u043e\u0432\u0430'             # Ядерна зброя готова
  'SuperweaponReady_Own_ParticleCannon'      = '\u0413\u0430\u0440\u043c\u0430\u0442\u0430 \u0433\u043e\u0442\u043e\u0432\u0430'                                   # Гармата готова
  'SuperweaponReady_Own_ScudStorm'           = '\u0423\u0434\u0430\u0440 \u0433\u043e\u0442\u043e\u0432\u0438\u0439'                                           # Удар готовий

  # Intruder detected - enemy heroes
  'EnemyBlackLotusDetected'     = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u0432\u043e\u0440\u043e\u0436\u043e\u0433\u043e \u0430\u0433\u0435\u043d\u0442\u0430'  # Виявлено ворожого агента
  'EnemyJarmenKellDetected'     = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u0432\u043e\u0440\u043e\u0436\u043e\u0433\u043e \u0441\u043d\u0430\u0439\u043f\u0435\u0440\u0430' # Виявлено ворожого снайпера
  'EnemyColonelBurtonDetected'  = '\u0412\u0438\u044f\u0432\u043b\u0435\u043d\u043e \u0432\u043e\u0440\u043e\u0436\u0438\u0439 \u0441\u043f\u0435\u0446\u043f\u0456\u0434\u0440\u043e\u0437\u0434\u0456\u043b' # Виявлено ворожий спецпідрозділ

  # Own heroes compromised
  'OwnBlackLotusDetected'       = '\u041d\u0430\u0448 \u0430\u0433\u0435\u043d\u0442 \u0440\u043e\u0437\u043a\u0440\u0438\u0442\u043e'                             # Наш агент розкрито
  'OwnJarmenKellDetected'       = '\u041d\u0430\u0448 \u0441\u043d\u0430\u0439\u043f\u0435\u0440 \u0440\u043e\u0437\u043a\u0440\u0438\u0442\u043e'                     # Наш снайпер розкрито
  'OwnColonelBurtonDetected'    = '\u041d\u0430\u0448 \u0441\u043f\u0435\u0446\u043f\u0456\u0434\u0440\u043e\u0437\u0434\u0456\u043b \u0440\u043e\u0437\u043a\u0440\u0438\u0442\u043e' # Наш спецпідрозділ розкрито

  # Superweapon launch warnings for the special powers we actually use
  'SuperweaponLaunched_Enemy_Sneak_Attack'    = '\u0412\u043e\u0440\u043e\u0436\u0430 \u0430\u0442\u0430\u043a\u0430 \u0437 \u0442\u0438\u043b\u0443'      # Ворожа атака з тилу
  'SuperweaponLaunched_Enemy_GPS_Scrambler'   = '\u0412\u043e\u0440\u043e\u0436\u0435 \u0433\u043b\u0443\u0448\u0456\u043d\u043d\u044f \u0437\u0432\u044f\u0437\u043a\u0443' # Вороже глушіння зв'язку
}

# ---------------------------------------------------------------------------
New-Item -ItemType Directory -Path (Join-Path $OutDir 'uk') -Force | Out-Null
$iniLines = New-Object System.Collections.Generic.List[string]
$iniLines.Add('; ============================================================================')
$iniLines.Add('; EvaUkrainian.ini  -  GENERATED by gen-eva-tts.ps1. Do not hand-edit.')
$iniLines.Add('; Ukrainian EVA lines, synthesised with espeak-ng (formant, no donor voice).')
$iniLines.Add('; All clips: mono / 22050 Hz / 16-bit PCM, matching the game.')
$iniLines.Add(';')
$iniLines.Add('; Ship as  Data\INI\Speech\EvaUkrainian.ini  (a NEW file - the Speech')
$iniLines.Add('; folder is loaded after the base Speech.ini, INI.cpp:206-220, so new')
$iniLines.Add('; DialogEvent names are added without redefining any base event).')
$iniLines.Add('; ============================================================================')
$iniLines.Add('')

$made = 0
$tmpTxt = Join-Path $OutDir '_line.txt'
foreach ($k in $lines.Keys) {
  $text = & $U $lines[$k]
  $name = 'EvaUkr_' + $k
  $wav  = Join-Path (Join-Path $OutDir 'uk') ($name + '.wav')

  # IMPORTANT: pass the text via a UTF-8 FILE, never as an argv argument.
  # On this build, a non-ASCII PowerShell string reaches espeak-ng already
  # mangled (verified: every clip came out byte-identical 24210 bytes = the
  # empty/?? rendering). Writing UTF-8 and using -f avoids the ANSI code page
  # entirely and produces correct Ukrainian (82348 bytes vs 24210 before).
  [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
  & $exe -v uk -s $Speed -p $Pitch -a $Amplitude -f $tmpTxt -w $wav 2>&1 | Out-Null
  if (-not (Test-Path $wav)) { Write-Host ("FAILED to synth {0}" -f $name); continue }

  # verify format
  $b = [System.IO.File]::ReadAllBytes($wav)
  $codec = [BitConverter]::ToUInt16($b,20); $ch = [BitConverter]::ToUInt16($b,22)
  $rate  = [BitConverter]::ToUInt32($b,24); $bits = [BitConverter]::ToUInt16($b,34)
  if ($codec -ne 1 -or $ch -ne 1 -or $rate -ne 22050 -or $bits -ne 16) {
    Write-Host ("FORMAT MISMATCH {0}: codec={1} ch={2} rate={3} bits={4}" -f $name,$codec,$ch,$rate,$bits)
  }

  # DialogEvent (streaming) - matches how base EVA lines are declared (Speech.ini:146)
  $iniLines.Add(('DialogEvent {0}' -f $name))
  $iniLines.Add(('  Filename = {0}.wav' -f $name))
  $iniLines.Add('  Volume= 90')
  $iniLines.Add('End')
  $iniLines.Add('')
  $made++
}

$iniPath = Join-Path $OutDir 'EvaUkrainian.ini'
$iniLines | Set-Content -LiteralPath $iniPath -Encoding ASCII

Write-Host ''
Write-Host ("Synthesised {0} clips -> {1}" -f $made, (Join-Path $OutDir 'uk'))
Write-Host ("Wrote {0}" -f $iniPath)
Write-Host ''
Write-Host 'NEXT: the clips land in Data\Audio\Speech\uk\ only if the game language'
Write-Host 'is "uk". Because AudioEventRTS::adjustForLocalization() tries the'
Write-Host 'language subfolder first and falls back (AudioEventRTS.cpp:793-806),'
Write-Host 'and our SKU reports "English", ship them under'
Write-Host '  Data\Audio\Speech\English\'
Write-Host 'instead - they will then be found by the normal English path.'
