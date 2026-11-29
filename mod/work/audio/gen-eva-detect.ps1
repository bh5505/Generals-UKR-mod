# gen-eva-detect.ps1 - synthesise the 6 missing SuperweaponDetected_Own/Ally EVA clips.
#
# WHY: Eva.ini has 49 EvaEvent blocks; the 4 Ukraine sides are the ONLY sides that
# carry rows for SuperweaponDetected_Own_* and SuperweaponDetected_Ally_* (no retail
# faction defines them - each non-Ukraine side has exactly 43 of 49 rows). Those 4x6
# rows were wired to GLA clips because no EvaUkr_* DialogEvent existed for them.
# This script creates the 6 missing clips so all 68 stale EVA rows can be re-pointed.
#
# DSP CHAIN: copied verbatim from mod\work\audio\gen-eva-english.ps1 (A-18, 2026-11-27),
# which is the generator that actually produced the 37 shipped clips (its mtime is 4 s
# before the WAV mtimes). Voice en / speed 150 / pitch 42 / amplitude 175 / RMS 5300,
# 300 Hz HP x2 + 3400 Hz LP x2, soft knee 30000, ceiling 32000, PCM mono 22050 Hz 16-bit.
#
# -SelfTest (default ON) re-renders an EXISTING line ('Low power.') through this exact
# chain and byte-compares it to the shipped EvaUkr_LowPower.wav. If that proof fails the
# script refuses to write anything. A check that has never failed is not a check, so
# -SelfTestNegative additionally renders a deliberately wrong line and proves the
# comparison FAILS (i.e. the test can distinguish).
#
# ASCII only (project rule).

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir    = 'mod\uk\Data\Audio\Speech\English',
  [string]$KeepDir   = 'mod\work\audio\tts\en',
  [string]$Voice     = 'en',
  [int]$Speed        = 150,
  [int]$Pitch        = 42,
  [int]$Amplitude    = 175,
  [double]$TargetRms = 5300.0,
  [switch]$SkipSelfTest,
  [switch]$SelfTestNegative
)
$ErrorActionPreference = 'Stop'

$root = Split-Path (Split-Path $PSScriptRoot) -Parent   # mod\work
$root = Split-Path $root -Parent                        # project root
if (-not (Test-Path $OutDir))    { $OutDir    = Join-Path $root $OutDir }
if (-not (Test-Path $KeepDir))   { $KeepDir   = Join-Path $root $KeepDir }

$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir

# ---------------------------------------------------------------------------
# The 6 new lines. Register matches the existing Detected family exactly:
#   'Enemy nuclear missile detected.'  (SuperweaponDetected_Enemy_Nuke)
# <= 5 words, imperative-flat duty-officer register, no contractions.
#
# NOTE ON SEMANTICS: _Own_ and _Ally_ Detected have NO retail precedent, so the
# wording is inferred from the event names and from the existing Own*Detected
# family ('Our agent is compromised.' / 'Our commando is compromised.').
# Cheap to re-record if the intended meaning differs.
# ---------------------------------------------------------------------------
$lines = [ordered]@{
  'SuperweaponDetected_Own_Nuke'             = 'Our nuclear missile detected.'
  'SuperweaponDetected_Own_ParticleCannon'   = 'Our particle cannon detected.'
  'SuperweaponDetected_Own_ScudStorm'        = 'Our himars is online.'
  'SuperweaponDetected_Ally_Nuke'            = 'Ally nuclear missile detected.'
  'SuperweaponDetected_Ally_ParticleCannon'  = 'Ally particle cannon detected.'
  'SuperweaponDetected_Ally_ScudStorm'       = 'Ally scud storm detected.'
}

# ---------------------------------------------------------------------------
# RBJ biquad section - verbatim from gen-eva-english.ps1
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
  $bw.Write([uint16]1)
  $bw.Write([uint16]1)
  $bw.Write([uint32]22050)
  $bw.Write([uint32]44100)
  $bw.Write([uint16]2)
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

function Render-Line([string]$text, [string]$destPath, [string]$tmpTxt, [string]$tmpWav) {
  [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
  Remove-Item $tmpWav -ErrorAction SilentlyContinue
  & $exe -v $Voice -s $Speed -p $Pitch -a $Amplitude -f $tmpTxt -w $tmpWav 2>&1 | Out-Null
  if (-not (Test-Path $tmpWav)) { throw "espeak produced no wav for: $text" }
  ConvertTo-EvaClip $tmpWav $destPath
}

# ---------------------------------------------------------------------------
New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null
$tmpTxt = Join-Path $KeepDir '_detect_line.txt'
$tmpWav = Join-Path $KeepDir '_detect_tmp.wav'

$fail = 0

# --------------------------- SELF-TEST -------------------------------------
if (-not $SkipSelfTest) {
  Write-Host '--- SELF-TEST: prove this DSP chain reproduces a shipped clip ---'
  $probe = Join-Path $KeepDir '_selftest.wav'
  Render-Line 'Low power.' $probe $tmpTxt $tmpWav
  $shipped = Join-Path $OutDir 'EvaUkr_LowPower.wav'
  if (-not (Test-Path $shipped)) { throw "self-test anchor missing: $shipped" }
  $hNew  = (Get-FileHash $probe   -Algorithm SHA256).Hash
  $hShip = (Get-FileHash $shipped -Algorithm SHA256).Hash
  Write-Host ("  rendered 'Low power.'  = {0}" -f $hNew.Substring(0,16))
  Write-Host ("  shipped EvaUkr_LowPower= {0}" -f $hShip.Substring(0,16))
  if ($hNew -ne $hShip) {
    throw "SELF-TEST FAILED: pipeline does not reproduce the shipped clip. Refusing to write. Compare $probe vs $shipped"
  }
  Write-Host '  BYTE-IDENTICAL -> chain matches the shipped 37 clips. PASS'

  if ($SelfTestNegative) {
    Write-Host '  negative control: rendering a DIFFERENT line must NOT match...'
    $probe2 = Join-Path $KeepDir '_selftest_neg.wav'
    Render-Line 'Unit lost.' $probe2 $tmpTxt $tmpWav
    $hNeg = (Get-FileHash $probe2 -Algorithm SHA256).Hash
    if ($hNeg -eq $hShip) { throw 'SELF-TEST NEGATIVE CONTROL FAILED: different text produced identical bytes - the test cannot distinguish.' }
    Write-Host '  negative control correctly differs. PASS'
    Remove-Item $probe2 -ErrorAction SilentlyContinue
  }
  Remove-Item $probe -ErrorAction SilentlyContinue
}

# --------------------------- GENERATE --------------------------------------
$made = 0
foreach ($k in $lines.Keys) {
  $name = 'EvaUkr_' + $k
  $dest = Join-Path $OutDir ($name + '.wav')
  if (Test-Path $dest) {
    Write-Host ("  SKIP (already exists): {0}" -f $name)
    continue
  }
  Render-Line $lines[$k] $dest $tmpTxt $tmpWav
  Write-Host ("  made {0,-46} <- `"{1}`"" -f $name, $lines[$k])
  $made++
}
Remove-Item $tmpWav -ErrorAction SilentlyContinue
Write-Host ("Generated {0} clips ({1} failures) -> {2}" -f $made, $fail, $OutDir)
Write-Host ("Voice={0} speed={1} pitch={2} amplitude={3} | band-limit 300-3400 Hz + RMS {4}" -f $Voice, $Speed, $Pitch, $Amplitude, $TargetRms)
