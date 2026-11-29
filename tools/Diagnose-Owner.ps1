# Diagnose-Owner.ps1
# ThingTemplate has BOTH 'Side' and 'Owner'. 'Owner' is the list of side strings allowed to build
# or own the object. If the starting building's Owner list does not include the Ukraine side,
# TheThingFactory::newObject() cannot assign it to that player -> the player spawns with ZERO
# objects -> VictoryConditions declares them defeated on frame 1 -> instant "you win".
$ErrorActionPreference = 'Stop'
$root = 'C:\Users\libby\Default Project'
$objDir = Join-Path $root 'mod\uk\Data\INI\Object'

function Get-Field([string]$path, [string]$field) {
  $t = [System.IO.File]::ReadAllText($path)
  $m = [regex]::Match($t, "(?m)^\s*$field\s*=\s*(.+)$")
  if ($m.Success) { return $m.Groups[1].Value.Trim() } else { return '' }
}

'=== Owner= on every Ukraine object (grouped) ==='
$rows = @()
foreach ($f in (Get-ChildItem $objDir -Filter 'Ukr-*.ini')) {
  $t = [System.IO.File]::ReadAllText($f.FullName)
  $m = [regex]::Match($t, '(?m)^Object\s+(\S+)')
  if (-not $m.Success) { continue }
  $rows += [pscustomobject]@{
    Object = $m.Groups[1].Value
    Owner  = (Get-Field $f.FullName 'Owner')
    Side   = (Get-Field $f.FullName 'Side')
  }
}
$rows | Group-Object Owner | Sort-Object Count -Descending | ForEach-Object {
  '   Owner="{0}"  x{1}' -f $_.Name, $_.Count
}

''
'=== THE CRITICAL ONES: starting building + starting worker ==='
$crit = @(
  @('Ukr_GLACommandCenter','Ukraine'),
  @('Ukr_Zel_UkraineCommandCenter','UkraineZelenskyy'),
  @('Ukr_Hrom_UkraineCommandCenter','UkraineHrom'),
  @('Ukr_Melnik_UkraineCommandCenter','UkraineMelnyk'),
  @('Ukr_GLAInfantryWorker','Ukraine'),
  @('Ukr_Zel_GLAInfantryWorker','UkraineZelenskyy'),
  @('Ukr_Hrom_GLAInfantryWorker','UkraineHrom'),
  @('Ukr_Melnik_GLAInfantryWorker','UkraineMelnyk')
)
$bad = 0
foreach ($c in $crit) {
  $o = $rows | Where-Object { $_.Object -eq $c[0] } | Select-Object -First 1
  if (-not $o) { '   MISSING OBJECT: ' + $c[0]; $bad++; continue }
  $owners = $o.Owner -split '\s+'
  $ok = ($owners -contains $c[1])
  $flag = if ($ok) { 'OK  ' } else { 'FAIL'; if ($c[1] -ne 'Ukraine') { } }
  if (-not $ok) { $bad++ }
  '   {0} {1,-32} side={2,-18} owner="{3}"' -f $flag, $o.Object, $o.Side, $o.Owner
}

''
'=== retail reference: what does GLACommandCenter use? ==='
$retail = Get-ChildItem (Join-Path $root 'mod\work\inizzh\Data\INI\Object') -Filter '*.ini' -ErrorAction SilentlyContinue |
  Select-String -Pattern '^Object\s+GLACommandCenter\s*$' -List | Select-Object -First 1
if ($retail) {
  $rl = [System.IO.File]::ReadAllLines($retail.Path)
  $s = ($rl | Select-String '^Object\s+GLACommandCenter\s*$').LineNumber
  for ($i=$s-1; $i -lt [Math]::Min($s+40,$rl.Count); $i++) {
    if ($rl[$i] -match '^\s*(Side|Owner|KindOf|MaxHealth|Geometry)\s*=') { '   ' + $rl[$i].Trim() }
  }
} else { '   retail GLACommandCenter not located' }

''
'   *** starting objects that a Ukraine player cannot own: ' + $bad
