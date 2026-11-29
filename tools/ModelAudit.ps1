# ModelAudit.ps1 - every Model= reference in the faction INI, resolved against
# (a) our shipped UKR w3d and (b) the base W3DZH.big directory. Reports missing.
param(
  [string]$Ini = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$BaseBig = 'C:\Program Files\EA Games\Command and Conquer Generals Zero Hour\Command and Conquer Generals Zero Hour\W3DZH.big'
)
$ErrorActionPreference = 'Stop'

# ---- base big entry names (lowercase basename, no extension) ----
$fs = [System.IO.File]::OpenRead($BaseBig)
$br = New-Object System.IO.BinaryReader($fs)
function ReadBE32($arr) { $x=[uint32]$arr[0];$y=[uint32]$arr[1];$z=[uint32]$arr[2];$w=[uint32]$arr[3]; [uint32](($x -shl 24) -bor (($y -shl 16) -band 0xFFFFFF) -bor (($z -shl 8) -band 0xFFFF) -bor ($w -band 0xFF)) }
$null = $br.ReadBytes(4)
$null = $br.ReadUInt32()
$numFiles = ReadBE32 $br.ReadBytes(4)
$null = ReadBE32 $br.ReadBytes(4)
$baseW3d = @{}
for ($i = 0; $i -lt $numFiles; $i++) {
  $null = ReadBE32 $br.ReadBytes(4)
  $null = ReadBE32 $br.ReadBytes(4)
  $bytes = New-Object System.Collections.Generic.List[byte]
  do { $c = $br.ReadByte(); if ($c -ne 0) { $bytes.Add($c) } } while ($c -ne 0)
  $path = [System.Text.Encoding]::ASCII.GetString($bytes.ToArray())
  if ($path -match '\.w3d$') {
    $nm = ($path -replace '^.*[\\/]', '') -replace '\.w3d$', ''
    $baseW3d[$nm.ToLower()] = $path
  }
}
$fs.Close()
"base w3d entries: $($baseW3d.Count)"

# ---- our shipped names ----
$ship = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) { $ship[$f.BaseName.ToLower()] = 1 }

# ---- INI walk ----
. (Join-Path $PSScriptRoot 'IniSource.ps1')
$ul = Read-FactionIni $Ini
$n = $ul.Count
$blocks = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $n; $i++) {
  if ($ul[$i] -match '^Object\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i;E=0}) }
  elseif ($ul[$i] -match '^ObjectReskin\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i;E=0}) }
}
for ($b = 0; $b -lt $blocks.Count; $b++) { if ($b -lt $blocks.Count-1) { $blocks[$b].E = $blocks[$b+1].S } else { $blocks[$b].E = $n } }

$missingByObj = @{}
$totalRefs = 0; $totalMissing = 0
foreach ($blk in $blocks) {
  $miss = New-Object System.Collections.Generic.List[string]
  for ($i = $blk.S; $i -lt $blk.E; $i++) {
    if ($ul[$i] -match '^\s*Model\s+=\s*(\S+)') {
      $m = $matches[1]
      if ($m -eq 'None' -or $m -eq 'NONE') { continue }
      $totalRefs++
      $k = $m.ToLower()
      $ok = $ship.ContainsKey($k) -or $baseW3d.ContainsKey($k)
      if (-not $ok) { $miss.Add($m); $totalMissing++ }
    }
  }
  if ($miss.Count -gt 0) { $missingByObj[$blk.N] = $miss }
}

"model refs checked : $totalRefs"
"unresolvable refs  : $totalMissing"
""
if ($missingByObj.Count -eq 0) { 'ALL MODEL REFERENCES RESOLVE' }
else {
  '=== UNRESOLVABLE MODEL REFERENCES (by object) ==='
  foreach ($k in ($missingByObj.Keys | Sort-Object)) {
    $u = $missingByObj[$k] | Select-Object -Unique
    $k + '  (' + $u.Count + ' distinct)'
    $u | ForEach-Object { '    ' + $_ }
  }
}
