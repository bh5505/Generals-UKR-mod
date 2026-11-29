# audio-compare.ps1 -- compare Ukraine synth clips vs retail GLA clips on the
# dimensions that actually decide "does this sound like a person or a robot".
param(
  [string]$UkCsv     = "$env:TEMP\uk-metrics.csv",
  [string]$RetailCsv = "$env:TEMP\retail-metrics.csv",
  [string]$EvaDir    = "C:\Users\libby\Default Project\mod\uk\Data\Audio\Speech\English"
)
$u = Import-Csv $UkCsv
$r = Import-Csv $RetailCsv | Where-Object { $_.Name -match '^(ire|iran|irpg)' }

function Stats($vals) {
  $v = @($vals | Where-Object { $_ -ne $null } | ForEach-Object { [double]$_ })
  if ($v.Count -eq 0) { return 'n/a' }
  $a = ($v | Measure-Object -Average).Average
  $mn = ($v | Measure-Object -Minimum).Minimum
  $mx = ($v | Measure-Object -Maximum).Maximum
  return ("avg={0:N1} min={1:N1} max={2:N1}" -f $a, $mn, $mx)
}

"### BAND ENERGY DISTRIBUTION (% of total power) ###"
"segment        Ukraine-synth   retail-GLA-voice"
$bands = @('B0_300','B300_600','B600_1200','B1k2_2k4','B2k4_3k6','B3k6_4k8','B4k8_6k','B6k_8k','B8k_up')
foreach ($b in $bands) {
  $uv = ($u | ForEach-Object { [double]$_.$b } | Measure-Object -Average).Average
  $rv = ($r | ForEach-Object { [double]$_.$b } | Measure-Object -Average).Average
  "{0,-12}   {1,10:N1}      {2,10:N1}" -f $b, $uv, $rv
}

""
"### ENERGY ABOVE 3.6 kHz (what makes a voice sound alive vs muffled) ###"
$uHi = ($u | ForEach-Object { [double]$_.B3k6_4k8 + [double]$_.B4k8_6k + [double]$_.B6k_8k + [double]$_.B8k_up } | Measure-Object -Average).Average
$rHi = ($r | ForEach-Object { [double]$_.B3k6_4k8 + [double]$_.B4k8_6k + [double]$_.B6k_8k + [double]$_.B8k_up } | Measure-Object -Average).Average
"Ukraine synth  : {0:N2} %" -f $uHi
"Retail GLA     : {0:N2} %" -f $rHi
"ratio          : {0:N1}x" -f ($rHi / [math]::Max($uHi, 0.001))

""
"### SPECTRAL CENTROID (brightness) ###"
"Ukraine : " + (Stats ($u | ForEach-Object { $_.CentroidHz }))
"Retail  : " + (Stats ($r | ForEach-Object { $_.CentroidHz }))

""
"### RMS LEVEL ###"
"Ukraine : " + (Stats ($u | ForEach-Object { $_.RMS }))
"Retail  : " + (Stats ($r | ForEach-Object { $_.RMS }))

""
"### DURATION ###"
"Ukraine : " + (Stats ($u | ForEach-Object { $_.Seconds }))
"Retail  : " + (Stats ($r | ForEach-Object { $_.Seconds }))

""
"### TRUE PEAK / CLIPPING ###"
"Ukraine clips at 32700+ : " + (@($u | Where-Object { [int]$_.Clipped -gt 0 }).Count)
"Ukraine peak avg        : " + (Stats ($u | ForEach-Object { $_.Peak }))
"Retail  peak avg        : " + (Stats ($r | ForEach-Object { $_.Peak }))

""
"### EVA CLIPS (band, same metrics) ###"
$e = @()
Get-ChildItem $EvaDir -Filter *.wav -File | ForEach-Object { $e += $_ }
$ecount = 0
$eHi = 0.0
foreach ($x in $e) { $ecount++ }
"EVA clip count: " + $ecount
"EVA total bytes: " + (($e | Measure-Object Length -Sum).Sum)
