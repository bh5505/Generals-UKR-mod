# reldod-bigindex.ps1 - read a .big index without extracting. READ-ONLY.
param([string]$BigPath = 'C:\Users\libby\Default Project\mod\dist\UkraineMod.big')
$ErrorActionPreference = 'Stop'
$fs = [System.IO.File]::OpenRead($BigPath)
$br = New-Object System.IO.BinaryReader($fs)
function Get-BE32([byte[]]$b) {
  [uint32]$x = $b[0]; [uint32]$y = $b[1]; [uint32]$z = $b[2]; [uint32]$w = $b[3]
  return [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($w -band 0xFF))
}
$magic = $br.ReadBytes(4); $magicStr = [System.Text.Encoding]::ASCII.GetString($magic)
$archSize = $br.ReadUInt32()
$nFiles = Get-BE32 $br.ReadBytes(4)
$firstEntry = Get-BE32 $br.ReadBytes(4)
$paths = New-Object System.Collections.Generic.List[string]
$sizes = New-Object System.Collections.Generic.List[long]
for ($i = 0; $i -lt $nFiles; $i++) {
  $o = Get-BE32 $br.ReadBytes(4)
  $s = Get-BE32 $br.ReadBytes(4)
  $by = New-Object System.Collections.Generic.List[byte]
  do { $c = $br.ReadByte(); if ($c -ne 0) { $by.Add([byte]$c) } } while ($c -ne 0)
  $paths.Add([System.Text.Encoding]::ASCII.GetString($by.ToArray()))
  $sizes.Add([long]$s)
}
$fs.Close()

"BIG        : $magicStr"
"archiveSize: $archSize"
"entries    : $nFiles"
"payload    : $([long](($sizes | Measure-Object -Sum).Sum))"
"fileLength : $((Get-Item $BigPath).Length)"
"headerMatch: $($archSize -eq (Get-Item $BigPath).Length)"
""

$bad = @($paths | Where-Object { $_ -match '^\s' -or $_ -match '^[A-Za-z]:' -or $_ -match 'Project' })
"entry names malformed (leading space / absolute / literal 'Project'): $($bad.Count)"
if ($bad.Count -gt 0) { $bad | Select-Object -First 20 | ForEach-Object { "   $_" } }

$bak = @($paths | Where-Object { $_ -match '\.bak' })
".bak entries packed: $($bak.Count)"
if ($bak.Count -gt 0) { $bak | ForEach-Object { "   $_" } }

$dot = @($paths | Where-Object { $_ -match '(^|\\)\.' })
"dotfile/._ entries: $($dot.Count)"

""
"--- by extension ---"
$paths | ForEach-Object {
  $e = [System.IO.Path]::GetExtension($_)
  if (-not $e) { $e = '(none)' }
  $e.ToLower()
} | Group-Object | Sort-Object Count -Descending | Select-Object -First 20 |
  ForEach-Object { "  {0,-12} {1}" -f $_.Name, $_.Count }

""
"--- top-level roots ---"
$paths | ForEach-Object { ($_ -split '\\')[0] } | Group-Object | Sort-Object Count -Descending |
  ForEach-Object { "  {0,-14} {1}" -f $_.Name, $_.Count }

""
"--- key entries present? ---"
foreach ($want in @('Data\Scripts\SkirmishScripts.scb',
                    'Data\INI\Object\Ukr-050_Ukr_Sokol.ini',
                    'Data\INI\Object\Ukr-065_Ukr_Liutyi.ini',
                    'Data\INI\Object\Ukr-070_Ukr_Minefield.ini',
                    'Data\INI\Upgrade\UkraineUpgrade.ini',
                    'Data\INI\CommandSet\Ukr_CommandSetRank3.ini',
                    'Data\INI\CommandSet\UkraineCommandSet.ini',
                    'Data\INI\CommandButton\UkraineHandwrittenButtons.ini',
                    'Data\English\generals.csf')) {
  $hit = @($paths | Where-Object { $_ -ieq $want })
  "  {0,-55} {1}" -f $want, $(if ($hit.Count -gt 0) { 'PRESENT' } else { 'MISSING' })
}
