# BisectFiles.ps1 - blanket one Ukraine INI at a time against a crashing base and vote.
#
# Uses BootTest.ps1's -Empty shadow mechanism (a tiny z-override.big), so each variant is
# a seconds-long pack rather than a 140 MB repack.
param(
  [Parameter(Mandatory=$true)][string]$Big,
  [int]$Reps = 2,
  [int]$TimeoutSec = 70,
  [string[]]$Files = @(),
  [string]$Label = ''
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$bt = Join-Path $w 'tools\BootTest.ps1'
# PowerShell trap: with -File, an array argument arrives comma-joined as ONE string.
$Files = @($Files | ForEach-Object { $_ -split ',' } | Where-Object { $_ -and $_.Trim() } | ForEach-Object { $_.Trim() })

function Vote([string]$tag, [string[]]$empty) {
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File $bt -Big $Big -Empty ($empty -join ',') -Reps $Reps -TimeoutSec $TimeoutSec 2>&1
  $b = ([regex]::Match(($o -join "`n"), 'booted=(\d+) crashed=(\d+) inconclusive=(\d+)'))
  $v = ($o | Select-String 'RESULT:').Line
  '{0,-58} {1}' -f $tag, ($v -replace 'RESULT:\s*', '')
}

if ($Files.Count -eq 0) {
  $Files = @(
    'Data\INI\Object\UkraineFaction.ini',
    'Data\INI\CommandSet\UkraineCommandSet.ini',
    'Data\INI\CommandButton\UkraineCommandButton.ini',
    'Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
    'Data\INI\Upgrade\UkraineUpgrade.ini',
    'Data\INI\Science\UkraineScience.ini',
    'Data\INI\PlayerTemplate\UkrainePlayerTemplate.ini',
    'Data\INI\SpecialPower\UkraineSpecialPower.ini',
    'Data\INI\ObjectCreationList\UkraineOCL.ini',
    'Data\INI\AIData\UkraineAIData.ini',
    'Data\INI\ControlBarScheme\UkraineControlBarScheme.ini',
    'Data\INI\Speech\EvaUkrainian.ini',
    'Data\INI\Eva.ini'
  )
}

"base = $Big   reps=$Reps   $Label"
foreach ($f in $Files) {
  Vote ("blank " + (Split-Path $f -Leaf)) @($f)
}
