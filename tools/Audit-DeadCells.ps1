# Audit-DeadCells.ps1 - which declared MappedImages in the UI atlases have NO consumer in the shipped INI?
# A cell with zero consumers cannot hurt the player, so it must never be reported as a cameo defect.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent; Set-Location $root
$hcdir = Join-Path $root 'mod\uk\Data\INI\MappedImages'
$inidir = Join-Path $root 'mod\uk\Data\INI'

# declarations (all MappedImage files, so cross-file references resolve)
$decl = @{}
foreach ($f in (Get-ChildItem $hcdir -Recurse -Filter *.ini)) {
  foreach ($ln in [System.IO.File]::ReadAllLines($f.FullName)) {
    if ($ln -match '^\s*MappedImage\s+(\S+)') { $decl[$Matches[1]] = $f.Name }
  }
}
# consumers: every INI that is NOT a MappedImage declaration file
$count = @{}
foreach ($f in (Get-ChildItem $inidir -Recurse -Filter *.ini)) {
  if ($f.FullName -like ('*' + [IO.Path]::DirectorySeparatorChar + 'MappedImages' + [IO.Path]::DirectorySeparatorChar + '*')) { continue }
  foreach ($ln in [System.IO.File]::ReadAllLines($f.FullName)) {
    $code = ($ln -split ';')[0]; $code = ($code -split '//')[0]
    foreach ($m in [regex]::Matches($code, '\b([A-Za-z_][A-Za-z0-9_]*)\b')) {
      $t = $m.Groups[1].Value
      if ($decl.ContainsKey($t)) { if (-not $count.ContainsKey($t)) { $count[$t] = 0 }; $count[$t]++ }
    }
  }
}
$dead = $decl.Keys | Where-Object { -not $count.ContainsKey($_) } | Sort-Object
'=== MappedImage declarations: {0}   with consumers: {1}   DEAD (0 consumers): {2}' -f $decl.Count, ($decl.Count - $dead.Count), $dead.Count
''
'--- dead cells by declaration file ---'
$dead | Group-Object { $decl[$_] } | Sort-Object Name | ForEach-Object {
  '  {0}  ({1})' -f $_.Name, $_.Count
  $_.Group | ForEach-Object { '      ' + $_ }
}
