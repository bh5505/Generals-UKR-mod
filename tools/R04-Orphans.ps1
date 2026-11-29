# R04-Orphans.ps1 - which MappedImage cells are ACTUALLY referenced by any CommandButton/INI?
# A cell nothing displays cannot be seen by a player, so a "duplicate" there is invisible.
# This decides which duplicate groups are real defects and which are dead data.
param(
  [string]$IniPath = 'mod\uk\Data\INI\MappedImages\HandCreated\UkraineMappedImages.INI',
  [string]$Names = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$iniDir = Join-Path $root 'mod\uk\Data\INI'
# 1. every mappedimage name + its sheet
$cells = @{}
foreach ($line in [IO.File]::ReadLines($IniPath)) {
  if ($line -match '^\s*MappedImage\s+(\S+)') { $cells[$Matches[1]] = 1 }
}
# 2. every reference to a MappedImage name anywhere in the mod INI tree
#    (ButtonImage / Texture paths, plus any bare token that equals a cell name)
$refs = @{}
$files = @(Get-ChildItem $iniDir -Recurse -Filter '*.ini')
foreach ($f in $files) {
  if ($f.FullName -eq (Resolve-Path $IniPath).Path) { continue }
  $txt = [IO.File]::ReadAllText($f.FullName)
  foreach ($n in $cells.Keys) {
    if ($txt.IndexOf($n, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
      if ($refs.ContainsKey($n)) { $refs[$n] = $refs[$n] + 1 } else { $refs[$n] = 1 }
    }
  }
}
# 3. also check MappedImages\ControlBarScheme etc. (already covered by the recursive walk)
$list = @()
if ($Names) { $list = @($Names -split ',' | Where-Object { $_ }) } else { $list = @($cells.Keys | Sort-Object) }
$orph = @(); $used = @()
foreach ($n in $list) {
  if (-not $cells.ContainsKey($n)) { '{0,-26} NO MAPPEDIMAGE' -f $n; continue }
  if ($refs.ContainsKey($n) -and $refs[$n] -gt 0) { $used += [pscustomobject]@{ name=$n; refs=$refs[$n] } }
  else { $orph += $n }
}
Write-Host ('MappedImage cells defined : ' + $cells.Count)
Write-Host ('referenced anywhere       : ' + $used.Count)
Write-Host ('ORPHANED (never displayed): ' + $orph.Count)
Write-Host ''
if ($list.Count -le 40) {
  Write-Host '--- requested cells ---'
  foreach ($n in $list) {
    if (-not $cells.ContainsKey($n)) { continue }
    $r = 0
    if ($refs.ContainsKey($n)) { $r = $refs[$n] }
    $tag = 'ORPHAN'
    if ($r -gt 0) { $tag = 'used' }
    '{0,-26} {1,-6} refs={2}' -f $n, $tag, $r
  }
}
Write-Host ''
Write-Host '--- all orphaned cells ---'
$orph | Sort-Object | ForEach-Object { '  ' + $_ }
