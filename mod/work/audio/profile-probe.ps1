# profile-probe.ps1 -- does the VOICE-PROFILES-PLAN actually separate?
# Renders the SAME line under each proposed profile into a TEMP dir (never the ship tree)
# and measures F0 / centroid / duration. ASCII only.
param(
  [string]$EspeakDir = 'C:\Users\libby\AppData\Local\Temp\opencode\espeak\out\eSpeak NG',
  [string]$OutDir = "$env:TEMP\profile-probe"
)
$ErrorActionPreference = 'Stop'
$exe = Join-Path $EspeakDir 'espeak-ng.exe'
if (-not (Test-Path $exe)) { throw "no espeak at $exe" }
$env:ESPEAK_DATA_PATH = $EspeakDir
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
Get-ChildItem $OutDir -Filter *.wav | Remove-Item -Force

# Same neutral sentence for every profile so ANY measured difference is the profile,
# not the words. Plus a 'shouted' line to test whether urgency survives.
$texts = @(
  @{ Id='neutral'; Txt='Tank here.' },
  @{ Id='shout';   Txt='Firing main gun!' }
)

# profiles from mod\work\audio\VOICE-PROFILES-PLAN.md section 2
$profiles = @(
  @{ Id='P1_CREW';    P=30; S=140; A=185 },
  @{ Id='P2_PILOT';   P=52; S=165; A=170 },
  @{ Id='P3_GRUNT';   P=44; S=150; A=175 },
  @{ Id='P4_SNEAK';   P=38; S=128; A=150 },
  @{ Id='P5_SHIPPED'; P=42; S=150; A=175 }
)

foreach ($pr in $profiles) {
  foreach ($tx in $texts) {
    $tf = Join-Path $OutDir ("txt_" + $pr.Id + "_" + $tx.Id + ".txt")
    [System.IO.File]::WriteAllText($tf, $tx.Txt, (New-Object System.Text.UTF8Encoding($false)))
    $wf = Join-Path $OutDir ("" + $pr.Id + "_" + $tx.Id + ".wav")
    & $exe -v 'gmw/uk-en' -s $pr.S -p $pr.P -a $pr.A -f $tf -w $wf 2>&1 | Out-Null
    if (-not (Test-Path $wf)) { throw "espeak produced nothing for $($pr.Id)/$($tx.Id)" }
  }
}
Write-Output ("rendered " + (Get-ChildItem $OutDir -Filter *.wav).Count + " probe clips into $OutDir")
Get-ChildItem $OutDir -Filter *.wav | ForEach-Object { $_.FullName }
