# A19-Wire.ps1 - parse Object\UkraineFaction.ini into object -> (ButtonImage, SelectPortrait,
# Buildable, BuildCost) rows, so every capture target maps to the exact INI ref it replaces.
$ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini'
$cur = $null
$rows = @{}
foreach ($ln in (Get-Content $ini)) {
  if ($ln -match '^Object\s+(\S+)') {
    $cur = $Matches[1]
    $rows[$cur] = @{ Btn=''; Prt=''; Cost=''; Kind='' }
  }
  elseif ($cur) {
    if ($ln -match '^\s*ButtonImage\s*=\s*(\S+)')   { $rows[$cur].Btn = $Matches[1] }
    if ($ln -match '^\s*SelectPortrait\s*=\s*(\S+)'){ $rows[$cur].Prt = $Matches[1] }
    if ($ln -match '^\s*BuildCost\s*=\s*(\S+)')    { $rows[$cur].Cost = $Matches[1] }
    if ($ln -match '^\s*KindOf\s*=.*?(STRUCTURE|VEHICLE|INFANTRY|AIRCRAFT)') { $rows[$cur].Kind = $Matches[1] }
    elseif ($ln -match '^\s*KindOf\s*=') {
      foreach ($k in @('STRUCTURE','AIRCRAFT','VEHICLE','INFANTRY')) {
        if ($ln -match $k) { $rows[$cur].Kind = $k; break }
      }
    }
  }
}
$rows.GetEnumerator() | Sort-Object Name | ForEach-Object {
  $v = $_.Value
  "{0}`t{1}`t{2}`t{3}`t{4}" -f $_.Key, $v.Kind, $v.Cost, $v.Btn, $v.Prt
} | Set-Content 'C:\Users\libby\Default Project\mod\work\ui\A19-object-wire.tsv' -Encoding ASCII
Get-Content 'C:\Users\libby\Default Project\mod\work\ui\A19-object-wire.tsv'
