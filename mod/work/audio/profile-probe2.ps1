# profile-probe2.ps1 -- how much separation can espeak-ng actually give us?
# Tests (a) the full pitch range, (b) +variant voices, (c) speed.
# Renders into TEMP only.
param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir = "$env:TEMP\profile-probe2"
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
$env:ESPEAK_DATA_PATH = $EspeakDir
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Get-ChildItem $OutDir -Filter *.wav | Remove-Item -Force
$tf = Join-Path $OutDir 'line.txt'
[System.IO.File]::WriteAllText($tf, 'Tank here.', (New-Object System.Text.UTF8Encoding($false)))

$job = New-Object System.Collections.ArrayList
# (a) pitch sweep across the whole usable range
foreach ($p in @(10,20,30,42,55,70,85,95)) {
  [void]$job.Add(@{ Id = ("pitch{0:D2}" -f $p); V='gmw/uk-en'; S=150; P=$p; A=175 })
}
# (b) espeak voice variants - genuinely different synthesis, not just f0 scaling
foreach ($v in 1..7) {
  [void]$job.Add(@{ Id = "variant$v"; V = "gmw/uk-en+mbrola"; S=150; P=42; A=175 })
}
# (c) speed sweep
foreach ($s in @(90,120,150,190,240)) {
  [void]$job.Add(@{ Id = ("speed{0:D3}" -f $s); V='gmw/uk-en'; S=$s; P=42; A=175 })
}

foreach ($j in $job) {
  $wf = Join-Path $OutDir ($j.Id + '.wav')
  & $exe -v $j.V -s $j.S -p $j.P -a $j.A -f $tf -w $wf 2>&1 | Out-Null
  if (-not (Test-Path $wf)) { Write-Output ("FAILED " + $j.Id + " voice=" + $j.V) }
}
Write-Output ("rendered " + (Get-ChildItem $OutDir -Filter *.wav).Count + " clips")
