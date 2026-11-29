# audio-census.ps1 -- read-only census of Eva.ini side->sound mapping.
# Pure ASCII. Emits TSV.
param(
  [string]$EvaPath = "$PSScriptRoot\..\..\uk\Data\INI\Eva.ini"
)

$lines = Get-Content -LiteralPath $EvaPath
$events = New-Object System.Collections.ArrayList
$cur = $null
$curSs = $null
foreach ($raw in $lines) {
  $l = $raw.TrimEnd()
  if ($l -match '^\s*;') { continue }
  if ($l -match '^\s*EvaEvent\s+(\S+)\s*$') {
    $cur = @{ Name = $Matches[1]; Priority = ''; Sides = (New-Object System.Collections.ArrayList) }
    continue
  }
  if ($null -ne $cur) {
    if ($l -match '^\s*Priority\s*=\s*(\S+)') { $cur.Priority = $Matches[1]; continue }
    if ($l -match '^\s*SideSounds\s*$') { $curSs = @{ Side = ''; Sounds = '' }; continue }
    if ($null -ne $curSs) {
      if ($l -match '^\s*Side\s*=\s*(\S+)') { $curSs.Side = $Matches[1]; continue }
      if ($l -match '^\s*Sounds\s*=\s*(\S+)') { $curSs.Sounds = $Matches[1]; continue }
      if ($l -match '^\s*End\s*$') {
        if ($curSs.Side -ne '' -or $curSs.Sounds -ne '') {
          [void]$cur.Sides.Add($curSs)
        }
        $curSs = $null
        continue
      }
    }
    if ($l -match '^End\s*$') {
      [void]$events.Add($cur)
      $cur = $null
      $curSs = $null
    }
  }
}

"EVENT`tPRIORITY`tSIDE`tSOUND" | Write-Output
foreach ($e in $events) {
  foreach ($s in $e.Sides) {
    "$($e.Name)`t$($e.Priority)`t$($s.Side)`t$($s.Sounds)" | Write-Output
  }
}

Write-Output ""
Write-Output "# SUMMARY"
Write-Output ("events=" + $events.Count)
$ukrSides = @('Ukraine')
$missing = @()
foreach ($e in $events) {
  $sides = $e.Sides | ForEach-Object { $_.Side }
  $ukr = $e.Sides | Where-Object { $_.Side -eq 'Ukraine' }
  $empty = @($e.Sides | Where-Object { $_.Sounds -eq '' }).Count
  if ($ukr.Count -eq 0) { $missing += $e.Name }
  if ($empty -gt 0) { Write-Output ("EMPTY_SOUND`t" + $e.Name + "`t" + $empty) }
}
Write-Output ("events_with_no_ukraine_entry=" + $missing.Count)
$missing | ForEach-Object { Write-Output ("NO_UKR`t" + $_) }
