# Adjudicate-BALANCE006.ps1
# Verify BALANCE-006's proposed fixes against the CURRENT tree. A finding is only "applied"
# if the number in the file now matches the recommendation.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
. (Join-Path $root 'tools\IniSource.ps1')

'=== BALANCE-006 finding ledger vs the live tree ==='
''
$checks = @(
  @{ Id='1'; Sev='A'; What='F-16 approval BuildTime 1700 -> 600'
     File='Data\INI\Upgrade\UkraineUpgrade.ini'; Block='Upgrade_UkrF16Approval'; Field='BuildTime'; Want=600 },
  @{ Id='2'; Sev='B'; What='Dobrobat (Ukr_StormVolunteer) BuildCost 450 -> 250'
     File='Data\INI\Object\Ukr-___Dobrobat'; ObjectField='BuildCost'; Want=250 },
  @{ Id='3'; Sev='B'; What='Fake T-72 gains DONT_AUTO_CRUSH_INFANTRY'
     File='Data\INI\Object\Ukr-066_Ukr_GAVehicleInflatableT72.ini'; KindOfContains='DONT_AUTO_CRUSH_INFANTRY' },
  @{ Id='4'; Sev='B'; What='M142 delivery BuildTime 840 -> 600'
     File='Data\INI\Upgrade\UkraineUpgrade.ini'; Block='Upgrade_UkrHimarsDelivery'; Field='BuildTime'; Want=600 }
)

foreach ($c in $checks) {
  '--- finding ' + $c.Id + ' [' + $c.Sev + '] ' + $c.What + ' ---'
  if ($c.KindOfContains) {
    $p = Join-Path $root ('mod\uk\' + $c.File)
    if (-not (Test-Path $p)) { '   FILE MISSING: ' + $c.File; ''; continue }
    $t = [System.IO.File]::ReadAllText($p)
    $has = $t -match $c.KindOfContains
    '   {0} {1}' -f $(if ($has) { 'APPLIED    ' } else { 'NOT APPLIED' }), $c.KindOfContains
    if ($has) { '   (also expected on the fake HIMARS for parity)' }
  }
  elseif ($c.ObjectField) {
    # Dobrobat: search every object file
    $hit = $null
    foreach ($f in (Get-ChildItem (Join-Path $root 'mod\uk\Data\INI\Object') -Filter 'Ukr-*.ini')) {
      $t = [System.IO.File]::ReadAllText($f.FullName)
      if ($t -match '(?m)^Object\s+Ukr_StormVolunteer\s*$') { $hit = $f.FullName; break }
    }
    if (-not $hit) { '   Ukr_StormVolunteer object not found'; ''; continue }
    $t = [System.IO.File]::ReadAllText($hit)
    $m = [regex]::Match($t, '(?m)^\s*BuildCost\s*=\s*([0-9.]+)')
    $cur = if ($m.Success) { [double]$m.Groups[1].Value } else { -1 }
    '   BuildCost now = {0}   want {1}   {2}' -f $cur, $c.Want, $(if ($cur -eq $c.Want) { 'APPLIED' } else { 'NOT APPLIED' })
  }
  else {
    $p = Join-Path $root ('mod\uk\' + $c.File)
    if (-not (Test-Path $p)) { '   FILE MISSING: ' + $c.File; ''; continue }
    $lines = [System.IO.File]::ReadAllLines($p)
    $inBlock = $false; $cur = -1
    for ($i=0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match ('^\s*Upgrade\s+' + [regex]::Escape($c.Block) + '\s*$')) { $inBlock = $true; continue }
      if ($inBlock -and $lines[$i] -match ('^\s*' + $c.Field + '\s*=\s*([0-9.]+)')) { $cur = [double]$matches[1]; break }
      if ($inBlock -and $lines[$i] -match '^\s*End\s*$') { break }
    }
    '   {0} now = {1}   want {2}   {3}' -f $c.Field, $cur, $c.Want, $(if ($cur -eq $c.Want) { 'APPLIED' } else { 'NOT APPLIED' })
  }
  ''
}
