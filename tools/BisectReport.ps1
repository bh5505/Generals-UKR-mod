# BisectReport.ps1 - run a set of bisect variants and print a compact table.
param([string]$Variants = '')
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$crash = 'C:\Users\libby\OneDrive\Documents\Command and Conquer Generals Zero Hour Data\ReleaseCrashInfo.txt'

function Run-One([string]$label, [string]$empties) {
  if ($empties) {
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BisectBoot.ps1') -Empty $empties 2>&1
  } else {
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BisectBoot.ps1') -Clear 2>&1
  }
  $result = ($o | Select-String 'RESULT:').Line
  $result = ($result -replace 'RESULT:\s*', '').Trim()
  $reason = ''
  if (Test-Path $crash) {
    $ln = @(Get-Content $crash | Where-Object { $_ -match 'Reason' })
    if ($ln.Count -gt 0) { $reason = ($ln[0] -replace '^;\s*Reason\s*', '').Trim() }
  }
  if ($reason.Length -gt 120) { $reason = $reason.Substring(0, 120) }
  '{0,-46} {1,-12} {2}' -f $label, $result, $reason
}

$sets = @(
  @{ n = 'baseline (full mod)'; e = '' },
  @{ n = 'empty ControlBarScheme+MappedImages'; e = 'Data\INI\ControlBarScheme\UkraineControlBarScheme.ini,Data\INI\MappedImages\UkraineMappedImages.INI' },
  @{ n = 'empty CommandSet'; e = 'Data\INI\CommandSet\UkraineCommandSet.ini' },
  @{ n = 'empty CommandButton x2'; e = 'Data\INI\CommandButton\UkraineCommandButton.ini,Data\INI\CommandButton\UkraineHandwrittenButtons.ini' },
  @{ n = 'empty Eva+Speech+AIData+Locomotor'; e = 'Data\INI\Eva.ini,Data\INI\Speech\EvaUkrainian.ini,Data\INI\AIData\UkraineAIData.ini,Data\INI\Locomotor\UkraineLocomotor.ini' }
)
foreach ($s in $sets) { Run-One $s.n $s.e }
