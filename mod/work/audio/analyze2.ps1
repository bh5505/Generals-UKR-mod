$c = Import-Csv 'C:\Users\libby\Default Project\mod\work\audio\census-classified.tsv' -Delimiter "`t"
'=== CHINA / USA names ==='
$c | Where-Object { $_.cls -in 'CHINA','USA' } | Group-Object val | Sort-Object Count -Descending | ForEach-Object { '{0}`t{1}`t{2}' -f $_.Group[0].cls, $_.Count, $_.Name }
''
'=== per-object summary (class counts) ==='
$c | Group-Object obj | ForEach-Object {
  $g = $_.Group
  $gl = ($g | Where-Object cls -eq 'GLA').Count
  $us = ($g | Where-Object cls -eq 'USA').Count
  $cn = ($g | Where-Object cls -eq 'CHINA').Count
  $si = ($g | Where-Object cls -eq 'SILENT').Count
  $ne = ($g | Where-Object cls -eq 'NEUTRAL?').Count
  '{0}`ttotal={1}`tGLA={2}`tUSA={3}`tCHN={4}`tSILENT={5}`tNEUTRAL={6}' -f $_.Name, $g.Count, $gl, $us, $cn, $si, $ne
} | Sort-Object
