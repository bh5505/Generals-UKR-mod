# A12-Portraits.ps1 - audit SelectPortrait / ButtonImage values on Ukraine objects.
# Why: Ukr_GLAInfantryWorker reads "SelectPortrait = SUWorker_L", i.e. a RETAIL GLA portrait on a
# Ukrainian unit. This lists every such case so the fix list is exact rather than anecdotal.
param([string]$Dir = 'mod\uk\Data\INI\Object')
$ErrorActionPreference = 'Stop'
$rows = @()
$cur = $null
foreach ($f in (Get-ChildItem $Dir -Filter *.ini)) {
  foreach ($ln in (Get-Content $f.FullName)) {
    if ($ln -match '^\s*Object\s+(\S+)') { $cur = $matches[1]; continue }
    if ($ln -match '^\s*SelectPortrait\s*=\s*(\S+)') {
      if ($cur -and $cur -match '^Ukr') { $rows += [pscustomobject]@{ Object = $cur; Kind = 'Portrait'; Image = $matches[1]; File = $f.Name } }
    }
  }
}
"Ukraine objects defining SelectPortrait: $($rows.Count)"
''
"--- grouped by image (a retail name is anything not containing 'ukr') ---"
$rows | Group-Object Image | Sort-Object Count -Descending | ForEach-Object {
  $img = $_.Name
  $isRetail = if ($img -match 'ukr') { '' } else { '   <== RETAIL GLA/USA/CHINA IMAGE' }
  "{0,4}  {1}{2}" -f $_.Count, $img, $isRetail
}
''
$retail = @($rows | Where-Object { $_.Image -notmatch 'ukr' })
"retail-portrait count: $($retail.Count) of $($rows.Count)"
''
"--- every affected object ---"
$retail | Sort-Object Object | Format-Table Object, Image -AutoSize | Out-String -Width 120
