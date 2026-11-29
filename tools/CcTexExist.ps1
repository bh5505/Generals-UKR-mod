# Which of our 46 CC texture names exist in TexturesZH.big, and at what sizes?
$ErrorActionPreference = 'Stop'
$names = @()
foreach ($l in (Get-Content 'C:\Users\libby\Default Project\mod\work\ukr_texmap.tsv')) {
  $p = ($l -split "`t")[0]
  $names += [System.IO.Path]::GetFileNameWithoutExtension($p).ToLower()
}
$bigNames = @()
foreach ($l in (Get-Content 'C:\Users\libby\Default Project\mod\work\txnames-full.txt')) {
  if ($l -match 'Art\\Textures\\(.+)$') { $bigNames += $matches[1] }
}
"base texture entries: $($bigNames.Count)"
foreach ($n in ($names | Sort-Object -Unique)) {
  $hit = $bigNames | Where-Object { $_ -eq ($n + '.dds') -or $_ -eq ($n + '.tga') }
  if ($hit) { "EXISTS  $n  ->  $hit" }
}
