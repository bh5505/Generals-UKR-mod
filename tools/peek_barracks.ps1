$lines = Get-Content 'C:\Users\libby\Default Project\mod\work\inizzh\FactionBuilding.ini'
"=== barracks object region (L21900-23400) Type/Name/first-Model lines:"
for ($i = 21899; $i -lt 23399; $i++) {
  $l = $lines[$i]
  if ($l -match '^\s*Type\s*=\s*(\S+)') { "L$($i + 1): Type = $($matches[1])" }
  elseif ($l -match '^\s*Name\s*=\s*(\S+)') { "L$($i + 1): Name = $($matches[1])" }
}
"=== Model refs with state context (first 3 states of the first barracks object):"
for ($i = 21950; $i -lt 22260; $i++) {
  $l = $lines[$i]
  if ($l -match '^\s*(ConditionState|Model)\s*=\s*(.*)$') { "L$($i + 1): $($l.Trim())" }
}
