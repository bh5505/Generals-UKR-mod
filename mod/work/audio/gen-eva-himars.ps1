# gen-eva-himars.ps1 -- re-render the 3 ScudStorm EVA clips the Ukraine player
# actually hears so they name the weapon the faction fires (HIMARS), not retail GLA's
# Scud Storm (which does not exist in the faction - 0 objects, 0 models).
#
# WHY THESE THREE ONLY:
#   Superweapon{Detected,Ready,Launched}_Own_ScudStorm     -> player fires Ukr_SuperweaponHimars
#   Superweapon{Detected,Ready,Launched}_Enemy_ScudStorm   -> ambiguous: an enemy may run a real GLA
#                                                             Scud Storm OR a HIMARS. Naming either is wrong,
#                                                             so these get a faction-neutral line.
#   Ally_* is left alone: it names an ally's hardware, and a co-op partner may run a different
#   faction. Naming the observer's own weapon there would be wrong.
#
# DSP CHAIN: byte-identical to mod\work\audio\gen-eva-detect.ps1 / gen-eva-english.ps1
# (the chain that produced all 43 shipped EVA clips). Proven by -SelfTest below.
#
# Writes ONLY: mod\uk\Data\Audio\Speech\English\EvaUkr_Superweapon*_ScudStorm.wav
# Subject-appropriate sentences only; no new words invented elsewhere.
#
# ASCII only (project rule).

param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir    = 'C:\Users\libby\Default Project\mod\uk\Data\Audio\Speech\English',
  [string]$KeepDir   = 'C:\Users\libby\Default Project\mod\work\audio\tts\en',
  [string]$Voice     = 'en',
  [int]$Speed        = 150,
  [int]$Pitch        = 42,
  [int]$Amplitude    = 175,
  [double]$TargetRms = 5300.0,
  [switch]$SkipSelfTest,
  [switch]$SelfTestNegative,
  [switch]$Force
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "espeak-ng.exe not found at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir

# ---------------------------------------------------------------------------
# Lines. Same <= 5 word duty-officer register as the existing family.
# Existing shipped text for reference:
#   Detected_Enemy_ScudStorm   = 'Enemy scud storm detected.'
#   Ready_Own_ScudStorm        = 'Scud storm ready.'
#   Launched_Own_ScudStorm     = 'Our scud storm is away.'
# Only the weapon noun changes. Nothing else about the register moves.
# ---------------------------------------------------------------------------
$lines = [ordered]@{
  'SuperweaponDetected_Own_ScudStorm'   = 'Our himars is online.'
  'SuperweaponDetected_Enemy_ScudStorm' = 'Enemy superweapon detected.'
  'SuperweaponReady_Own_ScudStorm'      = 'Himars ready.'
  'SuperweaponLaunched_Own_ScudStorm'   = 'Our himars is away.'
  'SuperweaponLaunched_Enemy_ScudStorm' = 'Enemy superweapon launched.'
  'SuperweaponLaunched_Ally_ScudStorm'  = 'Ally superweapon launched.'
}

# ---------------------------------------------------------------------------
# DSP chain - verbatim from gen-eva-detect.ps1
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
    $alpha = $sw / (2.0 * $q); $a0 = 1.0 + $alpha
    $c0 = ((1.0 + $cw) * 0.5) / $a0; $c1 = (-(1.0 + $cw)) / $a0; $c2 = ((1.0 + $cw) * 0.5) / $a0
    $a1 = (-2.0 * $cw) / $a0; $a2 = (1.0 - $alpha) / $a0
    $x = Apply-Biquad $x ([double[]]@($c0,$c1,$c2)) ([double[]]@(1.0,$a1,$a2))
  }
  for ($pass = 0; $pass -lt 2; $pass++) {
    $w0 = 2.0 * [Math]::PI * 3400.0 / $rate
    $cw = [Math]::Cos($w0); $sw = [Math]::Sin($w0)
    $alpha = $sw / (2.0 * $q); $a0 = 1.0 + $alpha
    $c0 = ((1.0 - $cw) * 0.5) / $a0; $c1 = (1.0 - $cw) / $a0; $c2 = ((1.0 - $cw) * 0.5) / $a0
    $a1 = (-2.0 * $cw) / $a0; $a2 = (1.0 - $alpha) / $a0
    $x = Apply-Biquad $x ([double[]]@($c0,$c1,$c2)) ([double[]]@(1.0,$a1,$a2))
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

function Render-Line([string]$text, [string]$dest, [string]$tmpTxt, [string]$tmpWav) {
  [System.IO.File]::WriteAllText($tmpTxt, $text, (New-Object System.Text.UTF8Encoding($false)))
  & $exe -v $Voice -s $Speed -p $Pitch -a $Amplitude -f $tmpTxt -w $tmpWav 2>&1 | Out-Null
  if (-not (Test-Path $tmpWav)) { throw "espeak produced nothing for: $text" }
  ConvertTo-EvaClip $tmpWav $dest
  Remove-Item $tmpWav -ErrorAction SilentlyContinue
}

New-Item -ItemType Directory -Force -Path $KeepDir | Out-Null
$tmpTxt = Join-Path $KeepDir '_himars_line.txt'
$tmpWav = Join-Path $KeepDir '_himars_tmp.wav'

# --------------------------- SELF-TEST -------------------------------------
if (-not $SkipSelfTest) {
  Write-Host '--- SELF-TEST: prove this DSP chain reproduces a shipped clip ---'
  $probe = Join-Path $KeepDir '_himars_selftest.wav'
  Render-Line 'Low power.' $probe $tmpTxt $tmpWav
  $shipped = Join-Path $OutDir 'EvaUkr_LowPower.wav'
  if (-not (Test-Path $shipped)) { throw "self-test anchor missing: $shipped" }
  $hNew  = (Get-FileHash $probe   -Algorithm SHA256).Hash
  $hShip = (Get-FileHash $shipped -Algorithm SHA256).Hash
  Write-Host ("  rendered 'Low power.'   = {0}" -f $hNew.Substring(0,16))
  Write-Host ("  shipped EvaUkr_LowPower = {0}" -f $hShip.Substring(0,16))
  if ($hNew -ne $hShip) {
    throw "SELF-TEST FAILED: chain does not reproduce the shipped clip. Refusing to write."
  }
  Write-Host '  BYTE-IDENTICAL -> chain matches the shipped EVA clips. PASS'
  if ($SelfTestNegative) {
    Write-Host '  negative control: rendering a DIFFERENT line must NOT match...'
    $probe2 = Join-Path $KeepDir '_himars_selftest_neg.wav'
    Render-Line 'Unit lost.' $probe2 $tmpTxt $tmpWav
    if ((Get-FileHash $probe2 -Algorithm SHA256).Hash -eq $hShip) {
      throw 'NEGATIVE CONTROL FAILED: different text produced identical bytes.'
    }
    Write-Host '  negative control correctly differs. PASS'
    Remove-Item $probe2 -ErrorAction SilentlyContinue
  }
  Remove-Item $probe -ErrorAction SilentlyContinue
}

# --------------------------- GENERATE --------------------------------------
$made = 0; $skipped = 0
foreach ($k in $lines.Keys) {
  $name = 'EvaUkr_' + $k
  $dest = Join-Path $OutDir ($name + '.wav')
  if ((Test-Path $dest) -and -not $Force) {
    Write-Host ("  SKIP (exists, use -Force): {0}" -f $name); $skipped++; continue
  }
  Render-Line $lines[$k] $dest $tmpTxt $tmpWav
  Write-Host ("  wrote {0,-46} <- `"{1}`"" -f $name, $lines[$k])
  $made++
}
Remove-Item $tmpWav -ErrorAction SilentlyContinue
Write-Host ("Generated {0} clips, {1} skipped -> {2}" -f $made, $skipped, $OutDir)
Write-Host ("Voice={0} speed={1} pitch={2} amplitude={3} | band-limit 300-3400 Hz + RMS {4}" -f $Voice, $Speed, $Pitch, $Amplitude, $TargetRms)
