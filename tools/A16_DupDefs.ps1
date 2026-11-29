# A16_DupDefs.ps1 - find MappedImage names defined MORE THAN ONCE across the overlay's
# engine-reachable directories (TextureSize_512 + HandCreated), as the engine would see them.
#
# WHY: INI_LOAD_OVERWRITE means the LAST definition wins. If a name is defined in both
# TextureSize_512 and HandCreated, whichever the engine reads second silently replaces the first -
# and every downstream gate that reads the file it happens to be pointed at will still say PASS.
param(
  [string]$MapDir='C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages'
)
$ErrorActionPreference='Stop'
$defs=@{}
foreach($f in (Get-ChildItem $MapDir -Recurse -Include '*.ini','*.INI')){
  $rel = $f.FullName.Substring($MapDir.Length).TrimStart('\')
  foreach($m in [regex]::Matches([System.IO.File]::ReadAllText($f.FullName),'(?m)^\s*MappedImage\s+(\S+)')){
    $n=$m.Groups[1].Value
    if(-not $defs.ContainsKey($n)){ $defs[$n]=New-Object System.Collections.Generic.List[string] }
    $defs[$n].Add($rel)
  }
}
"distinct MappedImage names : $($defs.Count)"
"total definitions          : $(($defs.Values | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum)"
''
$dups=@($defs.GetEnumerator() | Where-Object { $_.Value.Count -gt 1 })
"names defined more than once : $($dups.Count)"
if($dups.Count){
  ''
  $dups | Sort-Object Name | ForEach-Object { '  {0,-30} {1}' -f $_.Key, ($_.Value -join '  +  ') }
} else {
  'RESULT: no duplicate MappedImage names in the overlay'
}
''
'--- engine read order (Image.cpp:265-271) ---'
'  1. Data\INI\MappedImages\TextureSize_512'
'  2. Data\INI\MappedImages\HandCreated'
'directories present under the overlay:'
Get-ChildItem $MapDir -Directory | ForEach-Object { '  ' + $_.Name + '  (' + (@(Get-ChildItem $_.FullName -Filter '*.*' -File).Count) + ' files)' }
''
'files directly in MappedImages\ (NEVER parsed by the engine):'
$root=@(Get-ChildItem $MapDir -File)
if($root.Count){ $root | ForEach-Object { '  ' + $_.Name } } else { '  (none - correct)' }
