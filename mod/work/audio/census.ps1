# census.ps1 - extract every Voice*/Sound* reference from UkraineFaction.ini
# Output: TSV  object<TAB>scope(TOP|USS)<TAB>field<TAB>value
$ErrorActionPreference = 'Stop'
$path = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
$outPath = 'C:\Users\libby\Default Project\mod\work\audio\census-refs.tsv'
$lines = Get-Content $path
$obj = ''
$inUSS = $false
$out = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $lines.Count; $i++) {
  $l = $lines[$i]
  if ($l -match '^Object\s+(\S+)') { $obj = $Matches[1]; $inUSS = $false; continue }
  if ($l -match '^\s*UnitSpecificSounds\b') { $inUSS = $true; continue }
  if ($inUSS -and $l -match '^\s*End\b') { $inUSS = $false; continue }
  if ($l -match '^\s*(Voice[A-Za-z]*|Sound[A-Za-z]*)\s*=\s*([^\s;]+)') {
    $scope = if ($inUSS) { 'USS' } else { 'TOP' }
    $out.Add(($obj, $scope, $Matches[1], $Matches[2]) -join "`t")
  }
}
$out | Set-Content $outPath -Encoding UTF8
'refs: ' + $out.Count
'objects: ' + (($out | ForEach-Object { ($_ -split "`t")[0] } | Sort-Object -Unique).Count)
'names: ' + (($out | ForEach-Object { ($_ -split "`t")[3] } | Sort-Object -Unique).Count)
