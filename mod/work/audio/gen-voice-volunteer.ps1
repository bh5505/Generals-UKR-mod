# gen-voice-volunteer.ps1 -- a 2-clip SELECT set for Ukr_StormVolunteer.
#
# WHY: Ukr_StormVolunteer (OBJECT:UkrVolunteer, Melnyk's 220-credit unit) shares the
# Rebel voice set with Ukr_GLAInfantryRebel (OBJECT:UkrStrilets). That sharing is
# retail-faithful for the Rebel_donor, but it makes a Volunteer introduce itself as
# "Strilets here, command." - a wrong unit name, the same class of defect as the
# Shilka saying "quad cannon".
#
# The whole set cannot be forked: Saboteur/Sokol and the 4 worker objects share sets
# deliberately, and other units must not change. So this adds a MINIMAL select set
# (Select + Create only - the two lines that name the unit) and leaves every shared
# move/attack/fear clip on the existing Rebel set.
#
# DSP chain: byte-identical to gen-voice-rollout.ps1 (voice gmw/uk-en -s150 -p42 -a175,
# 300 Hz HP x2 + 3400 Hz LP x2, RMS 3200, soft knee, PCM mono 22050 16-bit).
# Proven by -SelfTest against the shipped ukrebsea.wav before writing anything.
#
# Writes:
#   mod\uk\Data\Audio\Sounds\ukvsea.wav, ukvseb.wav, ukvseh.wav
#   appends AudioEvent UkrVolunteerVoiceSelect / UkrVolunteerVoiceCreate to
#   mod\uk\Data\INI\Voice\UkrVoiceVolunteer.ini   (a NEW file; additive load order)
#
# ASCII only.

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$Root      = 'C:\Users\libby\Default Project',
  [string]$Voice     = 'gmw/uk-en',
  [int]$Speed        = 145,   # matches gen-rebel-voice.ps1: the Rebel set this unit joins
  [int]$Pitch        = 42,
  [int]$Amplitude    = 175,
  [double]$TargetRms = 3200.0,
  [switch]$SkipSelfTest,
  [switch]$Force
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir

$SoundsDir = Join-Path $Root 'mod\uk\Data\Audio\Sounds'
$VoiceIni  = Join-Path $Root 'mod\uk\Data\INI\Voice\UkrVoiceVolunteer.ini'
$KeepDir   = Join-Path $Root 'mod\work\audio\tts\uk-en'
New-Item -ItemType Directory -Force -Path $SoundsDir | Out-Null
New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null

# The custom accent voice must exist in the espeak data dir (written by gen-voice-rollout.ps1).
$voicePath = Join-Path $EspeakDir 'espeak-ng-data\lang\gmw\uk-en'
if (-not (Test-Path $voicePath)) {
  $voiceText = @(
    'name ukrainian-accent-english','language en','','tunes s1 c1 q1 e1','','speed 80','',
    'replace 00 D d','replace 00 T t','replace 00 w v','replace 00 V a','replace 00 3: o','replace 00 @2 a'
  ) -join "`n"
  [System.IO.File]::WriteAllText($voicePath, $voiceText + "`n", (New-Object System.Text.UTF8Encoding($false)))
}

# ---------------------------------------------------------------------------
# Lines. Distinct from Strilets ('Strilets here, command.' / 'Strilets ready for duty.')
# but same register: <= 5 words, flat duty-officer, no contractions.
# ---------------------------------------------------------------------------
$lines = [ordered]@{
  'ukvsea' = 'Volunteer here.'
  'ukvseb' = 'Dobrobat ready.'
  'ukvseh' = 'Volunteer ready for duty.'
}

# ---------------------------------------------------------------------------
# DSP chain - verbatim from gen-voice-rollout.ps1
# ---------------------------------------------------------------------------
function Apply-Biquad([double[]]$x, [double[]]$b, [double[]]$a) {
  $n = $x.Length; $y = New-Object 'double[]' $n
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
  $q = [Math]::Sqrt(2.0) / 2.0
  for ($p = 0; $p -lt 2; $p++) {
    $w0 = 2.0*[Math]::PI*300.0/$rate; $cw = [Math]::Cos($w0); $sw = [Math]::Sin($w0)
    $al = $sw/(2.0*$q); $a0 = 1.0+$al
    $c0 = ((1.0+$cw)*0.5)/$a0; $c1 = (-(1.0+$cw))/$a0; $c2 = ((1.0+$cw)*0.5)/$a0
    $a1 = (-2.0*$cw)/$a0; $a2 = (1.0-$al)/$a0
    $x = Apply-Biquad $x ([double[]]@($c0,$c1,$c2)) ([double[]]@(1.0,$a1,$a2))
  }
  for ($p = 0; $p -lt 2; $p++) {
    $w0 = 2.0*[Math]::PI*3400.0/$rate; $cw = [Math]::Cos($w0); $sw = [Math]::Sin($w0)
    $al = $sw/(2.0*$q); $a0 = 1.0+$al
    $c0 = ((1.0-$cw)*0.5)/$a0; $c1 = (1.0-$cw)/$a0; $c2 = ((1.0-$cw)*0.5)/$a0
    $a1 = (-2.0*$cw)/$a0; $a2 = (1.0-$al)/$a0
    $x = Apply-Biquad $x ([double[]]@($c0,$c1,$c2)) ([double[]]@(1.0,$a1,$a2))
  }
  return ,$x
}
function ConvertTo-VoiceClip([string]$wavPath, [string]$destPath) {
  $b = [System.IO.File]::ReadAllBytes($wavPath)
  $dataOff = -1; $dataLen = 0
  for ($i = 12; $i -lt $b.Length - 8; $i++) {
    if ($b[$i] -eq 0x64 -and $b[$i+1] -eq 0x61 -and $b[$i+2] -eq 0x74 -and $b[$i+3] -eq 0x61) {
      $dataOff = $i+8; $dataLen = [BitConverter]::ToUInt32($b, $i+4); break
    }
  }
  if ($dataOff -lt 0) { throw "no data chunk in $wavPath" }
  $n = [int]([uint32]$dataLen / 2)
  $x = New-Object 'double[]' $n
  for ($j = 0; $j -lt $n; $j++) { $x[$j] = [BitConverter]::ToInt16($b, $dataOff + $j*2) }
  $x = Band-Limit $x 22050
  $esum = 0.0
  for ($j = 0; $j -lt $n; $j++) { $esum += $x[$j]*$x[$j] }
  $rms = [Math]::Sqrt($esum / [Math]::Max(1, $n))
  if ($rms -lt 1.0) { throw "clip is silent after filtering: $wavPath" }
  $gain = $TargetRms / $rms
  if ($gain -gt 8.0) { $gain = 8.0 }
  $out = New-Object 'int16[]' $n
  for ($j = 0; $j -lt $n; $j++) {
    $v = $x[$j]*$gain; $a = [Math]::Abs($v)
    if ($a -gt 30000.0) {
      $a = 30000.0 + ($a - 30000.0)*0.25
      if ($a -gt 32000.0) { $a = 32000.0 }
      $v = [Math]::Sign($v)*$a
    }
    if ($v -gt 32000) { $v = 32000 } elseif ($v -lt -32000) { $v = -32000 }
    $out[$j] = [int16][Math]::Round($v)
  }
  $ms = New-Object System.IO.MemoryStream; $bw = New-Object System.IO.BinaryWriter($ms)
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('RIFF')); $bw.Write([uint32](36 + $n*2))
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('WAVEfmt ')); $bw.Write([uint32]16)
  $bw.Write([uint16]1); $bw.Write([uint16]1); $bw.Write([uint32]22050); $bw.Write([uint32]44100)
  $bw.Write([uint16]2); $bw.Write([uint16]16)
  $bw.Write([System.Text.Encoding]::ASCII.GetBytes('data')); $bw.Write([uint32]($n*2))
  $bytes = New-Object 'byte[]' ($n*2)
  [Buffer]::BlockCopy($out, 0, $bytes, 0, $n*2)
  $bw.Write($bytes); $bw.Flush()
  [System.IO.File]::WriteAllBytes($destPath, $ms.ToArray()); $bw.Close()
}
function Render-Line([string]$text, [string]$dest, [string]$tmpTxt, [string]$tmpWav) {
  [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
  & $exe -v $Voice -s $Speed -p $Pitch -a $Amplitude -f $tmpTxt -w $tmpWav 2>&1 | Out-Null
  if (-not (Test-Path $tmpWav)) { throw "espeak produced nothing for: $text" }
  ConvertTo-VoiceClip $tmpWav $dest
  Remove-Item $tmpWav -ErrorAction SilentlyContinue
}

$tmpTxt = Join-Path $KeepDir '_vol_line.txt'
$tmpWav = Join-Path $KeepDir '_vol_tmp.wav'

if (-not $SkipSelfTest) {
  Write-Host '--- SELF-TEST: prove this chain reproduces a shipped unit clip ---'
  $probe = Join-Path $KeepDir '_vol_selftest.wav'
  Render-Line 'Strilets here, command.' $probe $tmpTxt $tmpWav
  $ship = Join-Path $SoundsDir 'ukrebsea.wav'
  if (-not (Test-Path $ship)) { throw "anchor missing: $ship" }
  $hN = (Get-FileHash $probe -Algorithm SHA256).Hash
  $hS = (Get-FileHash $ship  -Algorithm SHA256).Hash
  Write-Host ("  rendered 'Strilets here, command.' = {0}" -f $hN.Substring(0,16))
  Write-Host ("  shipped ukrebsea                  = {0}" -f $hS.Substring(0,16))
  if ($hN -ne $hS) { throw 'SELF-TEST FAILED: chain does not reproduce ukrebsea.wav. Refusing to write.' }
  Write-Host '  BYTE-IDENTICAL -> chain matches the shipped unit clips. PASS'
  # negative control
  $probe2 = Join-Path $KeepDir '_vol_selftest_neg.wav'
  Render-Line 'Volunteer here.' $probe2 $tmpTxt $tmpWav
  if ((Get-FileHash $probe2 -Algorithm SHA256).Hash -eq $hS) { throw 'NEGATIVE CONTROL FAILED: different text, identical bytes.' }
  Write-Host '  negative control correctly differs. PASS'
  Remove-Item $probe, $probe2 -ErrorAction SilentlyContinue
}

$made = 0
$tsv = New-Object System.Text.StringBuilder
foreach ($snd in $lines.Keys) {
  $dest = Join-Path $SoundsDir ($snd + '.wav')
  if ((Test-Path $dest) -and -not $Force) { Write-Host ("  SKIP exists: {0}" -f $snd); continue }
  Render-Line $lines[$snd] $dest $tmpTxt $tmpWav
  Write-Host ("  wrote {0}.wav <- `"{1}`"" -f $snd, $lines[$snd])
  [void]$tsv.AppendLine(("{0}`t{1}`t{2}" -f $snd, 'UkrVolunteerVoiceSelect', $lines[$snd]))
  $made++
}
Remove-Item $tmpWav -ErrorAction SilentlyContinue

# ---------------------------------------------------------------------------
# Emit the two additive AudioEvents. Attributes copied from the retail
# RebelVoice* blocks the set is forked from, so mixing behaviour matches.
# ---------------------------------------------------------------------------
$ini = New-Object System.Text.StringBuilder
[void]$ini.AppendLine('; UkrVoiceVolunteer.ini - minimal select/create set for Ukr_StormVolunteer')
[void]$ini.AppendLine(';')
[void]$ini.AppendLine('; Ukr_StormVolunteer (OBJECT:UkrVolunteer) previously shared the whole Rebel set')
[void]$ini.AppendLine('; with Ukr_GLAInfantryRebel (OBJECT:UkrStrilets), so a Volunteer introduced itself')
[void]$ini.AppendLine('; as "Strilets here, command." Only the two unit-NAMING lines are forked; every')
[void]$ini.AppendLine('; shared move/attack/fear clip still comes from the Rebel set, which stays')
[void]$ini.AppendLine('; byte-identical for Strilets.')
[void]$ini.AppendLine(';')
[void]$ini.AppendLine('; Additive: the engine discards duplicate AudioEvent names (GameAudio.cpp:843-853),')
[void]$ini.AppendLine('; and Data\INI\Voice\* loads after Data\INI\Voice.ini, so no retail event is')
[void]$ini.AppendLine('; redefined and no non-Ukraine side is affected.')
[void]$ini.AppendLine(';')
[void]$ini.AppendLine('; Regenerate with: mod\work\audio\gen-voice-volunteer.ps1')
[void]$ini.AppendLine('')
[void]$ini.AppendLine('AudioEvent UkrVolunteerVoiceSelect')
[void]$ini.AppendLine('  Sounds = ukvsea ukvseb')
[void]$ini.AppendLine('  Control = random')
[void]$ini.AppendLine('  Volume = 90')
[void]$ini.AppendLine('  Type = ui voice player')
[void]$ini.AppendLine('End')
[void]$ini.AppendLine('')
[void]$ini.AppendLine('AudioEvent UkrVolunteerVoiceCreate')
[void]$ini.AppendLine('  Sounds = ukvseh')
[void]$ini.AppendLine('  Control = random')
[void]$ini.AppendLine('  Volume  = 110')
[void]$ini.AppendLine('  MinVolume = 100')
[void]$ini.AppendLine('  Priority = high')
[void]$ini.AppendLine('  Type = world global player')
[void]$ini.AppendLine('End')
[void]$ini.AppendLine('')
[System.IO.File]::WriteAllText($VoiceIni, $ini.ToString(), (New-Object System.Text.UTF8Encoding($false)))
Write-Host ("Generated {0} clips -> {1}" -f $made, $SoundsDir)
Write-Host ("Voice INI -> {0}" -f $VoiceIni)
