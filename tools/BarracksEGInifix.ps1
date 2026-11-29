# BarracksEGInifix.ps1 - fix concatenated-suffix model names in UkraineFaction.ini to the
# underscored form that matches the built W3D files (base convention UBBarrksEG_D).
# 'UKRBARRKSEG' + concat-suffix  ->  'UKRBARRKSEG' + '_suffix'   (Model lines, upper case)
# 'UKRBarrksEG' + concat-suffix  ->  'UKRBarrksEG' + '_suffix'   (Animation lines, mixed case)
# Bare 'UKRBARRKSEG' / 'UKRBarrksEG' (no suffix) are untouched.
param([Parameter(Mandatory=$true)][string]$Ini)
$ErrorActionPreference = 'Stop'
$subs = @(
'UKRBARRKSEGDNS','UKRBARRKSEG_DNS',
'UKRBARRKSEGENS','UKRBARRKSEG_ENS',
'UKRBARRKSEGDS','UKRBARRKSEG_DS',
'UKRBARRKSEGDN','UKRBARRKSEG_DN',
'UKRBARRKSEGES','UKRBARRKSEG_ES',
'UKRBARRKSEGNS','UKRBARRKSEG_NS',
'UKRBARRKSEGEN','UKRBARRKSEG_EN',
'UKRBARRKSEGD','UKRBARRKSEG_D',
'UKRBARRKSEGN','UKRBARRKSEG_N',
'UKRBARRKSEGS','UKRBARRKSEG_S',
'UKRBARRKSEGE','UKRBARRKSEG_E',
'UKRBarrksEGDNS','UKRBarrksEG_DNS',
'UKRBarrksEGENS','UKRBarrksEG_ENS',
'UKRBarrksEGDS','UKRBarrksEG_DS',
'UKRBarrksEGDN','UKRBarrksEG_DN',
'UKRBarrksEGES','UKRBarrksEG_ES',
'UKRBarrksEGNS','UKRBarrksEG_NS',
'UKRBarrksEGEN','UKRBarrksEG_EN',
'UKRBarrksEGD','UKRBarrksEG_D',
'UKRBarrksEGN','UKRBarrksEG_N',
'UKRBarrksEGS','UKRBarrksEG_S',
'UKRBarrksEGE','UKRBarrksEG_E'
)
$text = [System.IO.File]::ReadAllText($Ini)
$total = 0
for ($i = 0; $i -lt $subs.Count; $i += 2) {
  $old = $subs[$i]
  $new = $subs[$i+1]
  $c = [regex]::Matches($text, [regex]::Escape($old)).Count
  if ($c -gt 0) { $text = $text.Replace($old, $new); $total += $c; $c.ToString() + ' x ' + $old + ' -> ' + $new }
}
[System.IO.File]::WriteAllText($Ini, $text, (New-Object System.Text.UTF8Encoding($false)))
'total replacements: ' + $total
