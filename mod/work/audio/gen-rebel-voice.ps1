# gen-rebel-voice.ps1 - pilot: Slavic-accented English unit voice for the Strilets
# (Ukr_GLAInfantryRebel), B-08, 2026-11-28.
#
# WHY: the user asked to "repurpose the GLA sayings but do so in a Slavic accent so it
# sounds Ukrainian" for unit voice barks. A-18 (ENGLISH-EVA.md) found that plain espeak
# `en` is neutral and that `-v uk` ON ENGLISH TEXT falls back to the English dictionary
# (verified with --ipa: words come out tagged "(en)...(uk)" with unchanged phonemes), so
# a bare language switch gives only voice timbre, not an accent.
#
# VOICE (the fix): a custom espeak voice file `uk-en` installed into the portable
# espeak-ng-data (idempotent, written below). It keeps `language en` (English dictionary
# = intelligible) and applies UNCONDITIONAL phoneme substitutions toward the Ukrainian
# consonant/vowel inventory, using the `replace 00 <from> <to>` directive (same one
# retail espeak voice `en-029` uses for D->d, T->t):
#
#   replace 00 D d    /eth/ -> d     "this" -> "dis"
#   replace 00 T t    /th/  -> t     "think" -> "tink"
#   replace 00 w v    /w/   -> v     "we" -> "vi", "work" -> "vork"
#   replace 00 V a    /au/  -> a     "up" -> "ap"
#   replace 00 3: o   /3:r/ -> o     "first" -> "forst"
#   replace 00 @2 a   schwa in function words -> a     "the" -> "da"
#
# Remaining schwa variants are left English ON PURPOSE: A-18's "garbled" complaint came
# from wholesale vowel rewriting; keeping core schwas helps intelligibility while the
# consonant substitutions carry the accent.
#
# RADIO CHAIN: identical to A-18's gen-eva-english.ps1 (300 Hz HP x2 + 3400 Hz LP x2,
# cascaded RBJ biquads at 22050 Hz, soft knee above 30000, ceiling 32000).
#
# LEVELS: matched to the retail Rebel select clip irebsea.wav extracted from
# gen-AudioEnglish.big (RMS 3237, peak 32767, 0.80 s). Target RMS 3200.
#
# OUTPUT FORMAT: RIFF/WAVE, PCM 0x0001, mono, 22050 Hz, 16-bit (verified format).
#   Clips  -> mod\uk\Data\Audio\Sounds\ukreb*.wav   (packed by DeployMod.ps1)
#   Keep   -> mod\work\audio\tts\uk-en\             (provenance + IPA log)
#
# NOTE on scope: this is the PILOT set only (the Rebel's event set). The Storm Volunteer
# object uses the same retail events and can be re-pointed later with zero new work.
#
# Usage:
#   powershell -NoProfile -ExecutionPolicy Bypass -File mod\work\audio\gen-rebel-voice.ps1
#
# ASCII only (project rule).

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir    = 'mod\uk\Data\Audio\Sounds',
  [string]$KeepDir   = 'mod\work\audio\tts\uk-en',
  [string]$Voice     = 'gmw/uk-en',
  [int]$Speed        = 145,   # words/min; slightly under A-18's 150 so the accent lands
  [int]$Pitch        = 42,    # 0-99; same duty-officer register as the EVA set
  [int]$Amplitude    = 175,
  [double]$TargetRms = 3200.0  # retail irebsea.wav measures 3237 RMS
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8   # espeak-ng writes UTF-8 on stdout

if (-not (Test-Path $OutDir)) {
  $root = Split-Path (Split-Path $PSScriptRoot) -Parent   # mod\work
  $root = Split-Path $root -Parent                        # project root
  $OutDir  = Join-Path $root $OutDir
  $KeepDir = Join-Path $root $KeepDir
}
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir

# ---------------------------------------------------------------------------
# Custom voice file. Written into the portable espeak-ng-data on every run so the
# pipeline is self-contained (en-029 voice file is the retail precedent for `replace`).
# ---------------------------------------------------------------------------
New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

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
[System.IO.File]::WriteAllText((Join-Path $KeepDir 'uk-en-voice.txt'), $voiceText + "`n", (New-Object System.Text.UTF8Encoding($false)))

# ---------------------------------------------------------------------------
# Pilot lines. OUR OWN plain-English radio-register text - a Ukrainian squad leader's
# words, NOT a transcription of the retail American actor (no impersonation), and no
# Russian phrasing. "Strilets" is the unit's Ukrainian name (espeak reads it natively).
# Keyed "<event>|<soundname>" because one event may have several random variants.
# ---------------------------------------------------------------------------
$lines = [ordered]@{
  'UkrRebelVoiceSelect|ukrebsea'         = 'Strilets here, command.'
  'UkrRebelVoiceSelect|ukrebseb'         = 'Yes, command?'
  'UkrRebelVoiceMove|ukrebmoa'           = 'Moving out now.'
  'UkrRebelVoiceMove|ukrebmob'           = 'On the move.'
  'UkrRebelVoiceMove|ukrebmoc'           = 'Going to position.'
  'UkrRebelVoiceAttack|ukrebata'         = 'Opening fire!'
  'UkrRebelVoiceAttack|ukrebatb'         = 'Attacking target.'
  'UkrRebelVoiceCreate|ukrebseh'         = 'Strilets ready for duty.'
  'UkrRebelVoiceSubdue|ukrebsba'         = 'We take them alive.'
  'UkrRebelVoiceGarrison|ukrebgaa'       = 'Taking the building.'
  'UkrRebelVoiceFear|ukrebfea'           = 'We must fall back!'
  'UkrRebelVoiceCapture|ukrebcaa'        = 'Capturing the building.'
  'UkrRebelVoiceCapture|ukrebcab'        = 'Flag going up!'
  'UkrRebelVoiceBoobyTrapInstall|ukreba2a' = 'Trap is set.'
}

# ---------------------------------------------------------------------------
# RBJ biquad section (unchanged from gen-eva-english.ps1).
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

function ConvertTo-PilotClip([string]$wavPath, [string]$destPath) {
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
$tmpTxt = Join-Path $KeepDir '_line.txt'
$tmpWav = Join-Path $KeepDir '_tmp.wav'

$tb = New-Object System.Text.StringBuilder   # provenance: Name<TAB>text<TAB>IPA
$made = 0; $fail = 0
foreach ($k in $lines.Keys) {
  $parts = $k.Split('|')
  $event = $parts[0]
  $name  = $parts[1]
  $text  = $lines[$k]
  $dest  = Join-Path $OutDir ($name + '.wav')
  $keep  = Join-Path $KeepDir ($name + '.wav')

  [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
  & $exe -v $Voice -s $Speed -p $Pitch -a $Amplitude -f $tmpTxt -w $tmpWav 2>&1 | Out-Null
  if (-not (Test-Path $tmpWav)) { Write-Host ("FAILED synth {0}" -f $name); $fail++; continue }

  ConvertTo-PilotClip $tmpWav $keep
  Copy-Item $keep $dest -Force
  Remove-Item $tmpWav -ErrorAction SilentlyContinue

  $ipa = & $exe -q --ipa -v $Voice -s $Speed -f $tmpTxt 2>&1
  $ipa = (($ipa -join ' ') -replace '\s+', ' ').Trim()
  [void]$tb.AppendLine(('{0}`t{1}`t{2}' -f $name, $event, $text))
  [void]$tb.AppendLine(('{0}`tIPA: {1}' -f $name, $ipa))

  # format self-check per clip
  $b2 = [System.IO.File]::ReadAllBytes($dest)
  $codec = [BitConverter]::ToUInt16($b2, 20)
  $ch    = [BitConverter]::ToUInt16($b2, 22)
  $rate  = [BitConverter]::ToUInt32($b2, 24)
  $bits  = [BitConverter]::ToUInt16($b2, 34)
  $dataN = [int]([BitConverter]::ToUInt32($b2, 40) / 2)
  $sum = 0.0; $peak = 0
  for ($j = 0; $j -lt $dataN; $j++) {
    $v = [BitConverter]::ToInt16($b2, 44 + $j*2)
    $sum += [double]$v * $v
    if ([Math]::Abs($v) -gt $peak) { $peak = [Math]::Abs($v) }
  }
  $rms = [Math]::Round([Math]::Sqrt($sum / [Math]::Max(1, $dataN)), 0)
  Write-Host ("{0}  {1}Hz ch={2} bits={3} codec={4}  {5}s  RMS={6} peak={7}" -f `
    $name, $rate, $ch, $bits, $codec, [Math]::Round($dataN/22050.0, 2), $rms, $peak)
  if ($codec -ne 1 -or $ch -ne 1 -or $rate -ne 22050 -or $bits -ne 16) {
    Write-Host ("  FORMAT FAIL {0}" -f $name); $fail++
  }
  $made++
}
[System.IO.File]::WriteAllText((Join-Path $KeepDir 'uk-lines.tsv'), ($tb.ToString() -replace '`t', "`t"), (New-Object System.Text.UTF8Encoding($false)))

Write-Host ("Generated {0} clips ({1} failures) -> {2}" -f $made, $fail, $OutDir)
Write-Host ("Voice={0} speed={1} pitch={2} amplitude={3} | band-limit 300-3400 Hz + RMS {4}" -f $Voice, $Speed, $Pitch, $Amplitude, $TargetRms)
