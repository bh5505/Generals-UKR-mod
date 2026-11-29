# RetargetCCModels.ps1 - re-point CC Model=/Animation= lines in UkraineFaction.ini to Ukr* models.
param(
  [Parameter(Mandatory=$true)][string]$Ini
)
$ErrorActionPreference = 'Stop'

$modelMap = @{
  'UBCmdHQ'         = 'UkrCmdHQ'
  'UBCmdHQ_D'       = 'UkrCmdHQ_D'
  'UBCmdHQ_E'       = 'UkrCmdHQ_E'
  'UBCmdHQ_N'       = 'UkrCmdHQ_N'
  'UBCmdHQ_DN'      = 'UkrCmdHQ_DN'
  'UBCmdHQ_EN'      = 'UkrCmdHQ_EN'
  'UBCmdHQ_S'       = 'UkrCmdHQ'
  'UBCmdHQ_DS'      = 'UkrCmdHQ_D'
  'UBCmdHQ_ES'      = 'UkrCmdHQ_E'
  'UBCmdHQ_NS'      = 'UkrCmdHQ_N'
  'UBCmdHQ_DNS'     = 'UkrCmdHQ_DN'
  'UBCmdHQ_ENS'     = 'UkrCmdHQ_EN'
  'UBCmdHQEG'       = 'UkrCmdHQEG'
  'UBCmdHQEG_D'     = 'UkrCmdHQEG_D'
  'UBCmdHQEG_E'     = 'UkrCmdHQEG_E'
  'UBCmdHQEG_N'     = 'UkrCmdHQEG_N'
  'UBCmdHQEG_DN'    = 'UkrCmdHQEG_DN'
  'UBCmdHQEG_EN'    = 'UkrCmdHQEG_EN'
  'UBCmdHQEG_S'     = 'UkrCmdHQEG'
  'UBCmdHQEG_DS'    = 'UkrCmdHQEG_D'
  'UBCmdHQEG_ES'    = 'UkrCmdHQEG_E'
  'UBCmdHQEG_NS'    = 'UkrCmdHQEG_N'
  'UBCmdHQEG_DNS'   = 'UkrCmdHQEG_DN'
  'UBCmdHQEG_ENS'   = 'UkrCmdHQEG_EN'
  'UBCmdHQ_A4'      = 'UkrCmdHQ'
  'UBCmdHQ_A4N'     = 'UkrCmdHQ_N'
  'UBCmdHQ_A4S'     = 'UkrCmdHQ'
  'UBCmdHQ_A4SN'    = 'UkrCmdHQ_N'
  'UBCmdHQ_A6'      = 'UkrCmdHQ'
  'UBCmdHQ_A6N'     = 'UkrCmdHQ_N'
  'UBCmdHQ_A6S'     = 'UkrCmdHQ'
  'UBCmdHQ_A6SN'    = 'UkrCmdHQ_N'
  'UBCmdHQ_R'       = 'UkrCmdHQ_E'
}
$animMap = @{
  'UBCmdHQ.UBCmdHQ'       = 'UBCmdHQS.UBCmdHQS'
  'UBCmdHQ_D.UBCmdHQ_D'   = 'UBCmdHQS_D.UBCmdHQS_D'
  'UBCmdHQ_E.UBCmdHQ_E'   = 'UBCmdHQS_E.UBCmdHQS_E'
  'UBCmdHQ_N.UBCmdHQ_N'   = 'UBCmdHQS_N.UBCmdHQS_N'
  'UBCmdHQ_DN.UBCmdHQ_DN' = 'UBCmdHQS_DN.UBCmdHQS_DN'
  'UBCmdHQ_EN.UBCmdHQ_EN' = 'UBCmdHQS_EN.UBCmdHQS_EN'
  'UBCmdHQ_S.UBCmdHQ_S'   = 'UBCmdHQS.UBCmdHQS'
  'UBCmdHQ_DS.UBCmdHQ_DS' = 'UBCmdHQS_D.UBCmdHQS_D'
  'UBCmdHQ_ES.UBCmdHQ_ES' = 'UBCmdHQS_E.UBCmdHQS_E'
  'UBCmdHQ_NS.UBCmdHQ_NS' = 'UBCmdHQS_N.UBCmdHQS_N'
  'UBCmdHQ_DNS.UBCmdHQ_DNS' = 'UBCmdHQS_DN.UBCmdHQS_DN'
  'UBCmdHQ_ENS.UBCmdHQ_ENS' = 'UBCmdHQS_EN.UBCmdHQS_EN'
  'UBCmdHQ_A4.UBCmdHQ_A4'   = 'UBCmdHQS.UBCmdHQS'
  'UBCmdHQ_A4N.UBCmdHQ_A4N' = 'UBCmdHQS_N.UBCmdHQS_N'
  'UBCmdHQ_A4S.UBCmdHQ_A4S' = 'UBCmdHQS.UBCmdHQS'
  'UBCmdHQ_A4SN.UBCmdHQ_A4SN' = 'UBCmdHQS_N.UBCmdHQS_N'
  'UBCmdHQ_A6.UBCmdHQ_A6'   = 'UBCmdHQS.UBCmdHQS'
  'UBCmdHQ_A6N.UBCmdHQ_A6N' = 'UBCmdHQS_N.UBCmdHQS_N'
  'UBCmdHQ_A6S.UBCmdHQ_A6S' = 'UBCmdHQS.UBCmdHQS'
  'UBCmdHQ_A6SN.UBCmdHQ_A6SN' = 'UBCmdHQS_N.UBCmdHQS_N'
  'UBCmdHQ_R.UBCmdHQ_R'     = 'UBCmdHQS_E.UBCmdHQS_E'
}

$text = [System.IO.File]::ReadAllText($Ini)
$changed = 0
$rx = [regex]'(?m)^(\s*(?:Model|Animation)\s*=\s*)(UBCmdHQ[\w.]*)\s*$'
$newText = $rx.Replace($text, {
  param($m)
  $val = $m.Groups[2].Value
  if ($m.Groups[1].Value -match 'Animation') {
    $rep = $script:animMap[$val]
    if ($null -eq $rep) { return $m.Value }   # leave unmapped (e.g. EG anims) as-is
  } else {
    $rep = $script:modelMap[$val]
    if ($null -eq $rep) { throw "no model map for: $val" }
  }
  $script:changed++
  $m.Groups[1].Value + $rep
})
if ($changed -eq 0) { throw 'no lines changed - check patterns' }
[System.IO.File]::WriteAllText($Ini, $newText, (New-Object System.Text.UTF8Encoding $false))
"retargeted $changed Model/Animation lines in $Ini"
