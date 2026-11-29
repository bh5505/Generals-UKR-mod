# quality-verdict.ps1 -- assemble the evidence behind the shippable/not verdict.
# Compares our clips to RETAIL on the dimensions a player actually notices.
param(
  [string]$UkCsv     = "$env:TEMP\uk-metrics.csv",
  [string]$RetailCsv = "$env:TEMP\retail-metrics.csv",
  [string]$EvaDir    = "C:\Users\libby\Default Project\mod\uk\Data\Audio\Speech\English"
)
$u = Import-Csv $UkCsv | Where-Object { $_.Name -notmatch '^ukv' }
$r = Import-Csv $RetailCsv | Where-Object { $_.Name -match '^(ire|iran|irpg)' }

function P($v, $pct) { $s = @($v | Sort-Object); $i = [int]($s.Count * $pct); if ($i -ge $s.Count) { $i = $s.Count - 1 }; return $s[$i] }

"==================================================================="
" 1. WHAT A LISTENER HEARS FIRST: does it sound like a PERSON?"
"==================================================================="
""
"  a) Spectral richness above 3.6 kHz (breath, consonants, room):"
$uHi = ($u | ForEach-Object { [double]$_.B3k6_4k8 + [double]$_.B4k8_6k + [double]$_.B6k_8k + [double]$_.B8k_up } | Measure-Object -Average).Average
$rHi = ($r | ForEach-Object { [double]$_.B3k6_4k8 + [double]$_.B4k8_6k + [double]$_.B6k_8k + [double]$_.B8k_up } | Measure-Object -Average).Average
"       Ukraine synth : {0,6:N2} % of total energy" -f $uHi
"       Retail GLA    : {0,6:N2} % of total energy" -f $rHi
"       ratio         : {0,6:N1}x less top end than retail" -f ($rHi/[Math]::Max($uHi,0.001))
""
"  b) Mid-band dominance 600-1200 Hz (the 'nasal/formant buzz' zone):"
$uMid = ($u | ForEach-Object { [double]$_.B600_1200 } | Measure-Object -Average).Average
$rMid = ($r | ForEach-Object { [double]$_.B600_1200 } | Measure-Object -Average).Average
"       Ukraine synth : {0,6:N1} %" -f $uMid
"       Retail GLA    : {0,6:N1} %" -f $rMid
""
"  c) Loudness consistency (does every bark arrive at the same level?):"
$uRms = @($u | ForEach-Object { [double]$_.RMS })
$rRms = @($r | ForEach-Object { [double]$_.RMS })
"       Ukraine : min={0:N0} max={1:N0}  spread={2:N0}  (ratio {3:N2}x)" -f ($uRms|Measure-Object -Minimum).Minimum,($uRms|Measure-Object -Maximum).Maximum,(($uRms|Measure-Object -Maximum).Maximum-($uRms|Measure-Object -Minimum).Minimum),(($uRms|Measure-Object -Maximum).Maximum/[Math]::Max(($uRms|Measure-Object -Minimum).Minimum,1))
"       Retail  : min={0:N0} max={1:N0}  spread={2:N0}  (ratio {3:N2}x)" -f ($rRms|Measure-Object -Minimum).Minimum,($rRms|Measure-Object -Maximum).Maximum,(($rRms|Measure-Object -Maximum).Maximum-($rRms|Measure-Object -Minimum).Minimum),(($rRms|Measure-Object -Maximum).Maximum/[Math]::Max(($rRms|Measure-Object -Minimum).Minimum,1))
"       -> retail lets a shout be louder than a mumble. Ours normalises them flat."
""
"  d) Crest factor (transient snap of a shouted consonant):"
$uc = @($u | ForEach-Object { [double]$_.Peak/[double]$_.RMS })
$rc = @($r | ForEach-Object { [double]$_.Peak/[double]$_.RMS })
"       Ukraine : avg={0:N2}  p10={1:N2}  p90={2:N2}" -f (($uc|Measure-Object -Average).Average),(P $uc 0.1),(P $uc 0.9)
"       Retail  : avg={0:N2}  p10={1:N2}  p90={2:N2}" -f (($rc|Measure-Object -Average).Average),(P $rc 0.1),(P $rc 0.9)
""
"  e) Does every unit sound like the SAME speaker? (F0 spread across voice sets)"
"       Ukraine unit clips  F0 : p10={0:N0} median={1:N0} p90={2:N0} Hz" -f (P @($u|ForEach-Object{[double]$_.F0Hz}) 0.1),(P @($u|ForEach-Object{[double]$_.F0Hz}) 0.5),(P @($u|ForEach-Object{[double]$_.F0Hz}) 0.9)
"       Retail unit clips   F0 : p10={0:N0} median={1:N0} p90={2:N0} Hz" -f (P @($r|ForEach-Object{[double]$_.F0Hz}) 0.1),(P @($r|ForEach-Object{[double]$_.F0Hz}) 0.5),(P @($r|ForEach-Object{[double]$_.F0Hz}) 0.9)
""
"==================================================================="
" 2. VARIETY: does repeated clicking repeat the same waveform?"
"==================================================================="
"       (see dup-scan.ps1 output - 14 byte-identical clip groups, 38 of 151 clips)"
""
"==================================================================="
" 3. SIZE"
"==================================================================="
Get-ChildItem $EvaDir -Filter *.wav | ForEach-Object { [pscustomobject]@{ Name=$_.Name; KB=[math]::Round($_.Length/1KB,1) } } |
  Measure-Object KB -Sum -Average -Minimum -Maximum |
  ForEach-Object { "       EVA: {0} clips, {1:N0} KB total, avg {2:N1} KB" -f $_.Count, $_.Sum, $_.Average }
