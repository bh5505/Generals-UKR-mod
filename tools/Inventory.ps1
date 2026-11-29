# Inventory.ps1 - authoritative work inventory for the Ukraine art conversion.
# For every object in the faction INI that still uses donor (base) art, list:
#   object | kind | model names used | distinct textures that would be needed
# Output: mod\work\inventory.tsv  and a per-object summary on stdout.
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\w3dextract2\Art\W3D',
  [string]$Out     = 'C:\Users\libby\Default Project\mod\work\inventory.tsv'
)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'IniSource.ps1')
function U32([byte[]]$d, [int]$o) { return ([int]$d[$o]) -bor ([int]$d[$o+1] -shl 8) -bor ([int]$d[$o+2] -shl 16) -bor ([int]$d[$o+3] -shl 24) }
function Str([byte[]]$d, [int]$o, [int]$n) { $e = $o; while ($e -lt ($o + $n) -and $d[$e] -ne 0) { $e++ }; [System.Text.Encoding]::ASCII.GetString($d, $o, $e - $o) }

$ourModels = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) { $ourModels[$f.BaseName.ToLower()] = 1 }
$baseFiles = @{}
foreach ($f in (Get-ChildItem $BaseDir -Filter '*.w3d')) { $baseFiles[$f.BaseName.ToLower()] = $f.FullName }

$ul = Read-FactionIni $Ini
$blocks = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $ul.Count; $i++) {
  if ($ul[$i] -match '^Object\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i;K='Object'}) }
  elseif ($ul[$i] -match '^ObjectReskin\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i;K='Reskin'}) }
}
for ($b = 0; $b -lt $blocks.Count; $b++) { $blocks[$b].E = if ($b -lt $blocks.Count-1) { $blocks[$b+1].S } else { $ul.Count } }

$rows = New-Object System.Collections.Generic.List[string]
$tab = [string][char]9
foreach ($blk in $blocks) {
  $models = New-Object System.Collections.Generic.List[string]
  for ($i = $blk.S; $i -lt $blk.E; $i++) {
    if ($ul[$i] -match '^\s*Model\s*=\s*(\S+)') {
      $m = $matches[1]
      if ($m -eq 'None' -or $m -eq 'NONE') { continue }
      if ($models -notcontains $m) { $models.Add($m) }
    }
  }
  if ($models.Count -eq 0) { continue }
  $donor = New-Object System.Collections.Generic.List[string]
  foreach ($m in $models) { if (-not $ourModels.ContainsKey($m.ToLower())) { $donor.Add($m) } }
  if ($donor.Count -eq 0) { continue }   # already fully Ukrainian

  # textures needed = union of texture names across the donor source files we can find
  $tex = New-Object System.Collections.Generic.List[string]
  foreach ($m in $donor) {
    $src = $baseFiles[$m.ToLower()]
    if (-not $src) { continue }
    $b2 = [System.IO.File]::ReadAllBytes($src)
    function WT([int]$s, [int]$e) {
      $p = $s
      while ($p + 8 -le $e) {
        $cid = U32 $b2 $p
        $raw = U32 $b2 ($p + 4)
        $size = $raw -band 0x7FFFFFFF
        $data = $p + 8
        if ($size -le 0) { break }
        if (($data + $size) -gt $e) { break }
        if ($cid -eq 0x32 -and $size -ge 4) {
          $cap = [Math]::Min($size, 64)
          $t = (Str $b2 $data $cap).ToLower()
          if ($t -and $tex -notcontains $t) { $tex.Add($t) }
        }
        elseif ($raw -band 0x80000000) { WT $data ($data + $size) }
        $p = $data + $size
      }
    }
    WT 0 $b2.Length
  }
  $kind = 'Other'
  if ($blk.N -match 'Hole') { $kind = 'Hole' }
  elseif ($blk.N -match 'Infantry|Worker|Rebel|Volunteer|Terrorist|Hijacker|Saboteur|Sokol|Vesna|Liutyi|Bober|SpyDrone') { $kind = 'Infantry' }
  elseif ($blk.N -match 'Tank|Vehicle|Abrams|Jet|MIG|Drone|Scorpion|Marauder|Technical|BombTruck|QuadCannon|FPV') { $kind = 'Vehicle' }
  elseif ($blk.N -match 'Palace|ArmsDealer|SupplyStash|BlackMarket|TunnelNetwork|StingerSite|DemoTrap|HimarsBattery|PatriotBattery|Airfield|Shtab') { $kind = 'Building' }

  $rows.Add(($blk.K + $tab + $blk.N + $tab + $kind + $tab + $donor.Count + $tab + $tex.Count + $tab + ($models -join ' ') + $tab + ($tex -join ' ')))
}
$hdr = 'kind' + $tab + 'object' + $tab + 'class' + $tab + 'models' + $tab + 'textures' + $tab + 'modelNames' + $tab + 'textureNames'
[System.IO.File]::WriteAllLines($Out, (@($hdr) + $rows), (New-Object System.Text.UTF8Encoding($false)))

'=== remaining donor-art objects by class ==='
foreach ($k in @('Building','Hole','Infantry','Vehicle','Other')) {
  $g = @($rows | Where-Object { ($_ -split $tab)[2] -eq $k })
  if ($g.Count -eq 0) { continue }
  $sumt = 0; foreach ($r in $g) { $sumt += [int](($r -split $tab)[4]) }
  '{0,-9} objects={1,3}  donor models={2,4}  textures to author={3,4}' -f $k, $g.Count, ($g | ForEach-Object { [int](($_ -split $tab)[3]) } | Measure-Object -Sum).Sum, $sumt
  $g | Sort-Object | ForEach-Object {
    $p = $_ -split $tab
    '    {0,-34} models={1,3} tex={2,3}' -f $p[1], $p[3], $p[4]
  }
}
''
"written: $Out  ($($rows.Count) rows)"
