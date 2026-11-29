# A12-Portraits2.ps1 - list (object, SelectPortrait, ButtonImage) for every Ukraine object.
# Uses a simple line scan; no nested-scope $matches.
param([string]$Path = 'mod\uk\Data\INI\Object\UkraineFaction.ini')
$ErrorActionPreference = 'Stop'
$cur = ''
$portrait = ''; $button = ''
$out = @()
foreach ($ln in (Get-Content $Path)) {
  if ($ln -match '^\s*Object\s+(\S+)\s*$') {
    if ($cur -ne '' -and ($portrait -ne '' -or $button -ne '')) {
      $out += [pscustomobject]@{ Object = $cur; Portrait = $portrait; Button = $button }
    }
    $cur = $Matches[1]; $portrait = ''; $button = ''
  } elseif ($ln -match '^\s*SelectPortrait\s*=\s*(\S+)') {
    $portrait = $Matches[1]
  } elseif ($ln -match '^\s*ButtonImage\s*=\s*(\S+)') {
    $button = $Matches[1]
  }
}
if ($cur -ne '' -and ($portrait -ne '' -or $button -ne '')) {
  $out += [pscustomobject]@{ Object = $cur; Portrait = $portrait; Button = $button }
}
"objects with art refs: $($out.Count)"
$retail = @($out | Where-Object { ($_.Portrait -ne '' -and $_.Portrait -notmatch 'ukr') -or ($_.Button -ne '' -and $_.Button -notmatch 'ukr') })
"with at least one RETAIL (non-ukr) art reference: $($retail.Count)"
''
$retail | Sort-Object Object | Format-Table Object, Portrait, Button -AutoSize | Out-String -Width 130
