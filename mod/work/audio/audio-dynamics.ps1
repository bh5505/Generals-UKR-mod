# audio-dynamics.ps1 -- crest factor + intra-clip dynamics. The "robot tells".
param([string]$Root = "C:\Users\libby\Default Project")
$u = Import-Csv "$env:TEMP\uk-metrics.csv"
$r = Import-Csv "$env:TEMP\retail-metrics.csv" | Where-Object { $_.Name -match '^(ire|iran|irpg)' }

function Crest($row) { if ([double]$row.RMS -le 0) { return 0 }; [math]::Round([double]$row.Peak / [double]$row.RMS, 2) }

"### CREST FACTOR (peak/RMS). Higher = more transient, more 'shouted'. ###"
$uc = @($u | ForEach-Object { Crest $_ })
$rc = @($r | ForEach-Object { Crest $_ })
"Ukraine unit clips : avg={0:N2}  min={1:N2}  max={2:N2}" -f (($uc|Measure-Object -Average).Average), (($uc|Measure-Object -Minimum).Minimum), (($uc|Measure-Object -Maximum).Maximum)
"Retail  unit clips : avg={0:N2}  min={1:N2}  max={2:N2}" -f (($rc|Measure-Object -Average).Average), (($rc|Measure-Object -Minimum).Minimum), (($rc|Measure-Object -Maximum).Maximum)

""
"### RMS SPREAD ACROSS CLIPS (does the loud line sound louder than the quiet line?) ###"
$us = @($u | ForEach-Object { [double]$_.RMS }) | Sort-Object
$rs = @($r | ForEach-Object { [double]$_.RMS }) | Sort-Object
"Ukraine : p10={0:N0} median={1:N0} p90={2:N0}  spread(p90-p10)={3:N0}" -f $us[[int]($us.Count*0.1)], $us[[int]($us.Count*0.5)], $us[[int]($us.Count*0.9)], ($us[[int]($us.Count*0.9)] - $us[[int]($us.Count*0.1)])
"Retail  : p10={0:N0} median={1:N0} p90={2:N0}  spread(p90-p10)={3:N0}" -f $rs[[int]($rs.Count*0.1)], $rs[[int]($rs.Count*0.5)], $rs[[int]($rs.Count*0.9)], ($rs[[int]($rs.Count*0.9)] - $rs[[int]($rs.Count*0.1)])

""
"### EVA CLIPS (43) ###"
$evaDir = Join-Path $Root 'mod\uk\Data\Audio\Speech\English'
$tmp = Join-Path $env:TEMP 'eva-metrics.csv'
& (Join-Path $Root 'mod\work\audio\wav-analyze.ps1') -Path $evaDir 2>$null | Out-Null
if (Test-Path $tmp) { } 
