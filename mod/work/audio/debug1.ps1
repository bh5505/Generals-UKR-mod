$lines = Get-Content 'C:\Users\libby\Default Project\mod\work\audio\base-events.tsv'
$probe = $lines | Where-Object { $_ -like '*CommandCenterUSASelect*' }
'probe rows: ' + $probe.Count
$probe | ForEach-Object { '[' + $_ + ']' }
$p = ($probe | Select-Object -First 1) -split "`t"
'fields: ' + $p.Count
for ($i = 0; $i -lt $p.Count; $i++) { 'field ' + $i + ': [' + $p[$i] + ']' }
