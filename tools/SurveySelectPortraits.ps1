# SurveySelectPortraits.ps1 - the object -> SelectPortrait -> base _L source table.
#
# WHY: `SelectPortrait` is a DIFFERENT field from `ButtonImage` and was never repointed, so every
# unit portrait in the build bar is still base-game GLA/USA/China art. Before drawing anything we
# need, for every object, three facts in one place:
#   1. the object's current `SelectPortrait` value (base art)
#   2. that image's source texture + rect (the pixels we can restyle)
#   3. the same object's `ButtonImage`, hence the cameo class it already renders as
# (3) is what keeps the portrait consistent with the button: the portrait must be the same subject
# as the cameo the player already sees, at 120x96 instead of 60x48.
param(
  [string]$ObjIni = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$BtnDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton',
  [string]$RetailMap = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages'
)
$ErrorActionPreference = 'Stop'

# ---- base _L index: name -> texture + coords
$base = @{}
foreach ($f in (Get-ChildItem $RetailMap -Recurse -Filter *.ini)) {
  $lines = [System.IO.File]::ReadAllLines($f.FullName)
  $cur = $null
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $s = $lines[$i] -replace '\s*;.*$', ''
    if ($s -match '^\s*MappedImage\s+(\S+)') { $cur = $matches[1]; $base[$cur] = @{ T = ''; C = '' }; continue }
    if (-not $cur) { continue }
    if ($s -match '^\s*Texture\s*=\s*(\S+)') { $base[$cur].T = $matches[1] }
    if ($s -match '^\s*Coords\s*=\s*(.+)$') { $base[$cur].C = $matches[1].Trim() }
    if ($s -match '^\s*End\s*$') { $cur = $null }
  }
}

# ---- ButtonImage per object (from construct buttons)
$objBtn = @{}
foreach ($f in (Get-ChildItem $BtnDir -Filter *.ini)) {
  $cur = $null; $bi = $null; $ob = $null
  foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
    $s = $line -replace '\s*;.*$', ''
    if ($s -match '^\s*CommandButton\s+(\S+)') { if ($cur -and $ob) { $objBtn[$ob] = $bi }; $cur = $matches[1]; $bi = $null; $ob = $null; continue }
    if ($s -match '^\s*ButtonImage\s*=\s*(\S+)') { $bi = $matches[1] }
    if ($s -match '^\s*Object\s*=\s*(\S+)') { $ob = $matches[1] }
  }
  if ($cur -and $ob) { $objBtn[$ob] = $bi }
}

# ---- object -> SelectPortrait, and DisplayName for context
$rows = New-Object System.Collections.Generic.List[object]
. (Join-Path $PSScriptRoot 'IniSource.ps1')
$lines = Read-FactionIni $ObjIni
$cur = $null; $sp = $null; $dn = $null
function Emit {
  param($o, $p, $d)
  if (-not $o) { return }
  $src = if ($p -and $base.ContainsKey($p)) { $base[$p] } else { $null }
  $script:rows.Add([pscustomobject]@{
    Object = $o
    Display = $d
    SelectPortrait = $p
    Button = $script:objBtn[$o]
    Texture = if ($src) { $src.T } else { '' }
    Coords = if ($src) { $src.C } else { 'MISSING' }
  })
}
foreach ($l in $lines) {
  if ($l -match '^\s*Object\s+([^=\s]+)\s*$') {
    Emit $cur $sp $dn
    $cur = $matches[1]; $sp = $null; $dn = $null; continue
  }
  if ($l -match '^\s*SelectPortrait\s*=\s*(\S+)') { $sp = $matches[1] }
  if ($l -match '^\s*DisplayName\s*=\s*(\S+)' -and -not $dn) { $dn = $matches[1] }
}
Emit $cur $sp $dn

$rows | Sort-Object Object | ForEach-Object {
  $b = '(no button)'
  if ($_.Button) { $b = $_.Button }
  '{0,-32} {1,-20} {2,-20} {3,-28} {4}' -f $_.Object, ($_.Display -replace '^OBJECT:', ''), $_.SelectPortrait, $b, $_.Texture
}
''
"objects with a SelectPortrait : $(($rows | Where-Object { $_.SelectPortrait }).Count)"
"distinct SelectPortrait values: $((($rows | Where-Object { $_.SelectPortrait }).SelectPortrait | Sort-Object -Unique).Count)"
"portraits with an unresolvable source: $((($rows | Where-Object { $_.Coords -eq 'MISSING' }).Count))"
