$w = 'C:\Users\libby\Default Project'
$u = Join-Path $w 'mod\uk\Data\INI\Object\UkraineFaction.ini'
$ul = Get-Content $u
$n = $ul.Count
$blocks = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $n; $i++) {
  if ($ul[$i] -match '^Object\s+(\S+)') { $blocks.Add(@{T='O';N=$matches[1];S=$i;E=0}) }
  elseif ($ul[$i] -match '^ObjectReskin\s+(\S+)') { $blocks.Add(@{T='R';N=$matches[1];S=$i;E=0}) }
}
for ($b = 0; $b -lt $blocks.Count; $b++) { if ($b -lt $blocks.Count-1) { $blocks[$b].E = $blocks[$b+1].S } else { $blocks[$b].E = $n } }
'REAL objects: ' + $blocks.Count
''
$done = New-Object System.Collections.Generic.List[string]
$pend = New-Object System.Collections.Generic.List[object]
foreach ($blk in $blocks) {
  $ukr = 0; $tot = 0
  for ($i = $blk.S; $i -lt $blk.E; $i++) {
    if ($ul[$i] -match '^\s*Model\s+=\s*(\S+)') { $m = $matches[1]; if ($m -ne 'None' -and $m -ne 'NONE') { $tot++; if ($m -match '^[Uu]kr|^UKR') { $ukr++ } } }
  }
  if ($ukr -gt 0) { $done.Add($blk.N); continue }
  if ($tot -eq 0) { continue }
  $k = 'Veh'
  if ($blk.N -match 'Hole') { $k = 'Hole' }
  elseif ($blk.N -match 'Palace|ArmsDealer|SupplyStash|BlackMarket|TunnelNetwork|StingerSite|DemoTrap|HimarsBattery|PatriotBattery|Airfield|Shtab|CommandCenter|Barracks') { $k = 'Build' }
  elseif ($blk.N -match 'Infantry|Worker|Rebel|Volunteer|Terrorist|Hijacker|Saboteur|Sokol|Vesna|Liutyi|Bober|SpyDrone') { $k = 'Inf' }
  $pend.Add(@{Name=$blk.N;Cat=$k;Models=$tot})
}
'ART DONE (' + $done.Count + '): ' + ($done -join ', ')
''
'PENDING by category:'
foreach ($c in @('Build','Hole','Inf','Veh')) {
  $g = @($pend | Where-Object { $_.Cat -eq $c })
  $slots = 0; foreach ($x in $g) { $slots += $x.Models }
  '  ' + $c + ' = ' + $g.Count + ' objects, ' + $slots + ' model slots'
  $g | Sort-Object { -$_.Models } | ForEach-Object { '      ' + $_.Name + '  (' + $_.Models + ')' }
}
''
'TOTAL pending objects: ' + $pend.Count
'TOTAL objects: ' + $blocks.Count
