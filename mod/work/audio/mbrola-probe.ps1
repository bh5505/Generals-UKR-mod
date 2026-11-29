# mbrola-probe.ps1 -- does the mbrola voice family give genuinely DIFFERENT
# voices (different formants), unlike espeak -p which only moves F0?
param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir = "$env:TEMP\mbrola-probe"
)
$ErrorActionPreference = 'Continue'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
$env:ESPEAK_DATA_PATH = $EspeakDir
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Get-ChildItem $OutDir -Filter *.wav -Remove -ErrorAction SilentlyContinue | Out-Null

# Same sentence everywhere so only the voice differs.
$tf = Join-Path $OutDir 'line.txt'
[IO.File]::WriteAllText($tf, 'The tank is moving to the forward position now.', (New-Object Text.UTF8Encoding($false)))

$voices = @('gmw/uk-en','mb/mb-en1','mb/mb-us1','mb/mb-us2','mb/mb-us3','mb/mb-de1-en','en-gb-x-rp','en-us','en-gb-x-gbclan')
foreach ($v in $voices) {
  $safe = ($v -replace '[\\/]','_')
  $wf = Join-Path $OutDir ($safe + '.wav')
  $out = & $exe -v $v -s 150 -p 42 -a 175 -f $tf -w $wf 2>&1
  if (Test-Path $wf) {
    "OK    $v  ($((Get-Item $wf).Length) bytes)"
  } else {
    "FAIL  $v  -> " + ($out -join ' ').Trim()
  }
}
