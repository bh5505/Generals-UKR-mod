# AD-RoleRefs.ps1 - for a set of MappedImage names, print every referencing line with its
# ROLE (ButtonImage / SelectPortrait / ScienceImage / ...) and the owning CommandButton or
# object block. This is what makes "visible" evidence rather than assumption.
# Pure ASCII. Read-only.
param(
  [string]$Names = '',
  [string]$Filter = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$iniDir = Join-Path $root 'mod\uk\Data\INI'
$hcName = 'UkraineMappedImages.INI'
$list = @($Names -split ',' | Where-Object { $_ })

$blockRe = '^\s*(CommandButton|MappedImage|Upgrade|Science|Object|PlayerTemplate)\s+(\S+)'
foreach ($f in (Get-ChildItem $iniDir -Recurse -Filter '*.ini' | Sort-Object FullName)) {
  if ($f.Name -eq $hcName) { continue }
  $lines = [IO.File]::ReadAllLines($f.FullName)
  $block = ''
  for ($i = 0; $i -lt $lines.Count; $i++) {
    # strip ; comments first - a commented-out ButtonImage is NOT a reference and
    # counting it would make "visible" a lie (this bug was live in the first version).
    $raw = $lines[$i]
    $code = $raw
    $semi = $raw.IndexOf(';')
    if ($semi -ge 0) { $code = $raw.Substring(0, $semi) }
    if ($code.Trim() -eq '') { continue }
    $m = [regex]::Match($code, $blockRe)
    if ($m.Success) { $block = $m.Groups[1].Value + ' ' + $m.Groups[2].Value }
    foreach ($n in $list) {
      if ($code.IndexOf($n, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        if ($Filter -and $lines[$i] -notmatch $Filter) { continue }
        $role = ''
        $rm = [regex]::Match($lines[$i], '^\s*(\w+)\s*=')
        if ($rm.Success) { $role = $rm.Groups[1].Value }
        '{0,-34} :{1,-5} [{2,-42}] {3,-16} {4}' -f `
          $f.Name, $i, $block, $role, $lines[$i].Trim()
        break
      }
    }
  }
}
