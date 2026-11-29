# A19-CameoGroup.ps1 - group UpgradeCameo lines by object.
$ErrorActionPreference = 'Stop'
$c = [System.IO.File]::ReadAllLines('C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini')
$obj = ''; $groups = @{}
for ($i = 0; $i -lt $c.Count; $i++) {
  if ($c[$i] -match '^Object\s+(\S+)') { $obj = $Matches[1]; continue }
  if ($c[$i] -match '^\s*UpgradeCameo[123]\s*=\s*(\S+)') {
    $u = (($c[$i] -split '=')[1] -split ';')[0].Trim()
    $key = $obj
    if (-not $groups.ContainsKey($key)) { $groups[$key] = New-Object System.Collections.Generic.List[string] }
    [void]$groups[$key].Add($u)
  }
}
foreach ($k in ($groups.Keys | Sort-Object)) {
  Write-Host ($k + ': ' + (($groups[$k] | Sort-Object -Unique) -join ', '))
}
$all = @{}; foreach ($k in $groups.Keys) { foreach ($u in $groups[$k]) { $all[$u] = $groups[$k].Count } }
Write-Host ('--- objects carrying cameo refs: ' + $groups.Count + '; distinct upgrades: ' + $all.Count + '; total lines: ' + (($groups.Values | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum))
