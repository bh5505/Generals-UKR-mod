$lines = Get-Content 'C:\Users\libby\Default Project\mod\work\inizzh\FactionBuilding.ini'
$start = 21997
$name = $null
for ($i = $start; $i -ge [Math]::Max(0, $start - 400); $i--) {
  if ($lines[$i] -match '^\s*Name\s*=\s*(\S+)') { $name = $matches[1]; $nameLine = $i + 1; break }
}
"object: $name (Name line $nameLine)"
$end = $lines.Count
for ($i = $nameLine; $i -lt $lines.Count; $i++) {
  if ($i -ne ($nameLine - 1) -and ($lines[$i] -match '^\s*Name\s*=')) { $end = $i; break }
}
"block: L$nameLine..L$end ($($end - $nameLine + 1) lines)"
"--- Model/Animation refs in block:"
for ($i = $nameLine - 1; $i -lt $end; $i++) {
  if ($lines[$i] -match '^\s*(Model|Animation)\s*=\s*(\S+)') {
    "  L$($i + 1): {0,-10} = {1}" -f $matches[1], $matches[2]
  }
}
