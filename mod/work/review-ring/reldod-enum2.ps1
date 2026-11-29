# reldod-enum2.ps1 - enumerate faction objects correctly, handling ObjectReskin.
# READ-ONLY.
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$objDir = Join-Path $w 'mod\uk\Data\INI\Object'
$files = @(Get-ChildItem $objDir -Filter '*.ini' | Where-Object { $_.Name -match '^Ukr-\d{3}_' } | Sort-Object Name)

$rows = New-Object System.Collections.Generic.List[object]
foreach ($f in $files) {
  $lines = Get-Content $f.FullName
  $objName = ''; $reskinOf = ''; $objType = 'Object'
  $dispName = ''; $tooltip = ''; $btnImage = ''; $selPortrait = ''
  $models = New-Object System.Collections.Generic.List[string]
  $lineCount = 0
  foreach ($ln in $lines) {
    $lineCount++
    if ($ln -match '^ObjectReskin\s+(\S+)\s+(\S+)') { $objName = $Matches[1]; $reskinOf = $Matches[2]; $objType = 'ObjectReskin'; continue }
    if ($ln -match '^Object\s+(\S+)') { $objName = $Matches[1]; $objType = 'Object'; continue }
    if ($ln -match '^\s*DisplayName\s*=\s*(\S+)') { $dispName = $Matches[1]; continue }
    if ($ln -match '^\s*Tooltip\s*=\s*(\S+)') { $tooltip = $Matches[1]; continue }
    if ($ln -match '^\s*ButtonImage\s*=\s*(\S+)') { $btnImage = $Matches[1]; continue }
    if ($ln -match '^\s*SelectPortrait\s*=\s*(\S+)') { $selPortrait = $Matches[1]; continue }
    if ($ln -match '^\s*Model\s*=\s*(\S+)') { [void]$models.Add($Matches[1]); continue }
  }
  if (-not $objName) { continue }   # prologue / comments only
  $k = ($objName -replace '^Ukr_(Zel_|Hrom_|Melnik_)?', '')
  $kind = 'other'
  if ($k -match 'Hole') { $kind = 'hole' }
  elseif ($k -match 'Infantry|Worker|Rebel|Volunteer|Trooper|Terrorist|AngryMob|Hijacker|Saboteur|Sokol|Vesna|Shtab|Spy') { $kind = 'infantry' }
  elseif ($k -match 'Tank|Vehicle|Jet|Drone|Bober|Liutyi|FPV|F16|MIG|Himars|Technical|BombTruck|Scorpion|Marauder|QuadCannon') { $kind = 'vehicle' }
  elseif ($k -match 'CommandCenter|Barracks|Palace|ArmsDealer|SupplyStash|BlackMarket|Tunnel|Stinger|DemoTrap|Battery|Airfield|DragonTeeth|Minefield') { $kind = 'building' }
  [void]$rows.Add([pscustomobject]@{
    File = $f.Name; Object = $objName; ObjType = $objType; ReskinOf = $reskinOf; Kind = $kind
    DisplayName = $dispName; Tooltip = $tooltip
    ButtonImage = $btnImage; SelectPortrait = $selPortrait
    Models = ($models -join ';'); Lines = $lineCount
    FileTime = $f.LastWriteTime.ToString('yyyy-MM-dd HH:mm')
  })
}
$rows | Export-Csv -Path (Join-Path $w 'mod\work\review-ring\reldod-objects.csv') -NoTypeInformation -Encoding UTF8
"objects: $($rows.Count)"
$rows | Group-Object Kind | ForEach-Object { "  {0,-9} {1}" -f $_.Name, $_.Count }
$rows | Group-Object ObjType | ForEach-Object { "  type {0}: {1}" -f $_.Name, $_.Count }
