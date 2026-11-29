$ev = Get-Content 'C:\Users\libby\Default Project\mod\work\audio\base-events.tsv' |
  ForEach-Object { $p = $_ -split "`t"; [pscustomobject]@{ file = $p[0]; line = [int]$p[1]; name = $p[2]; sounds = $p[3] } }
'total events: ' + $ev.Count
$sel = $ev | Where-Object { $_.name -match 'Select' }
'select events: ' + $sel.Count
$sel | Out-File 'C:\Users\libby\Default Project\mod\work\audio\select-events.txt' -Encoding UTF8
$mec = $ev | Where-Object { $_.name -match 'MoveStart|Loop|Ambient|Idle|Enter|Exit|Eject|Crush|Salvage|Supply|ClearMine|Build|Repair' }
$mec.Count
$mec | Out-File 'C:\Users\libby\Default Project\mod\work\audio\mech-events.txt' -Encoding UTF8
