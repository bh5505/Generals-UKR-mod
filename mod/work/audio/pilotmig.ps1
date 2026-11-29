$c = Import-Csv 'C:\Users\libby\Default Project\mod\work\audio\census-refs.tsv' -Delimiter "`t" -Header obj,scope,field,val
$c | Where-Object { $_.val -match 'Pilot|Mig|Mig' } | ForEach-Object { '{0}`t{1}`t{2}`t{3}' -f $_.obj, $_.scope, $_.field, $_.val }
