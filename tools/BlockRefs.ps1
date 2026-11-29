# BlockRefs.ps1 - dump Model/Animation/DrawModule refs for a named Object block
# usage: BlockRefs.ps1 -Ini <file> -Obj <ObjectName> [-RefsOnly]
param(
  [Parameter(Mandatory=$true)][string]$Ini,
  [Parameter(Mandatory=$true)][string]$Obj
)
$ErrorActionPreference = 'Stop'
$lines = Get-Content $Ini
$start = -1
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match "^\s*Object\s+$([regex]::Escape($Obj))\s*$") { $start = $i; break }
}
if ($start -lt 0) { "object $Obj not found in $Ini"; exit 1 }
$end = $lines.Count
for ($i = $start + 1; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^\s*Object\s+\S+') { $end = $i; break }
}
"object $Obj : L$($start + 1)..L$end ($($end - $start) lines)"
for ($i = $start; $i -lt $end; $i++) {
  $t = $lines[$i].Trim()
  if ($t -match '^(Model|Animation|Draw\s*Module|ModelConditionState|AcceptableAircraft)\b' -or $t -match '^Model\s*=' -or $t -match '^Animation\s*=') {
    "  L$($i + 1): $t"
  }
}
