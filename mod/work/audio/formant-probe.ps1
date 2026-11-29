# formant-probe.ps1 -- THE decisive test: does espeak -p move FORMANTS (speaker
# identity) or only F0 (pitch of the same speaker)?
# Method: render the same line at pitch 15 and pitch 85, then compare the
# band-energy ENVELOPE of the two. If only F0 moved, the envelope is unchanged
# and the voice is recognisably the same speaker, just higher/lower.
param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir = "$env:TEMP\formant-probe"
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
$env:ESPEAK_DATA_PATH = $EspeakDir
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Get-ChildItem $OutDir -Filter *.wav | Remove-Item -Force

$texts = @{
  'a' = 'The tank is moving to the forward position now.'
  'i' = 'We will be in position before first light today.'
}
$pitches = @(15, 85)
foreach ($k in $texts.Keys) {
  $tf = Join-Path $OutDir "t_$k.txt"
  [IO.File]::WriteAllText($tf, $texts[$k], (New-Object Text.UTF8Encoding($false)))
  foreach ($p in $pitches) {
    $wf = Join-Path $OutDir ("p{0:D2}_$k.wav" -f $p)
    & $exe -v 'gmw/uk-en' -s 140 -p $p -a 175 -f $tf -w $wf 2>&1 | Out-Null
  }
}
"rendered:"
Get-ChildItem $OutDir -Filter '*.wav' | ForEach-Object { "  " + $_.Name }
