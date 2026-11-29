# UiScienceRepoint.ps1 - validate (and optionally apply) the ButtonImage repoint for the drawn
# science cameos.
#
# Why a tool and not a hand edit: the whole point of this batch is that a mistyped ButtonImage
# draws NOTHING (findImageByName returns null; ControlBar.cpp:2498) and no existing gate catches
# it. So the mapping lives in one table here, and this script proves, mechanically:
#
#   1. every target name exists in our MappedImage INI
#   2. every target texture file exists in the overlay
#   3. every rect lies inside its texture bounds
#   4. no target name collides with a base-game MappedImage name
#   5. after applying, every ButtonImage in the overlay resolves to SOME MappedImage
#      (base-game included), so there are zero blank squares
#
# Usage
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\UiScienceRepoint.ps1
#       -> report only, exits non-zero if any check fails
#   powershell ... -File tools\UiScienceRepoint.ps1 -Apply
#       -> rewrites the ButtonImage lines in place (leaves a .bak-sci copy once)
param(
  [switch]$Apply,
  [string]$CmdDir  = 'C:\Users\libby\Default Project\mod\uk\Data\INI\CommandButton',
  [string]$ImageDir = 'C:\Users\libby\Default Project\mod\uk\Data\INI\MappedImages',
  [string]$TexDir  = 'C:\Users\libby\Default Project\mod\uk\Art\Textures',
  [string]$BaseImageRoot = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI\MappedImages',
  # Backups go OUTSIDE the ship tree. mod\uk is packed wholesale into the .big, and
  # CheckShipHygiene.ps1 fails a deploy on any *.bak* under it (that is exactly how 26 stale
  # backups once shipped and shadowed live definitions).
  [string]$BackupDir = 'C:\Users\libby\Default Project\mod\work\ui\superseded\button-backup'
)
$ErrorActionPreference = 'Stop'

# ------------------------------------------------------------------ the mapping
# left  = the new drawn MappedImage
# right = the placeholder ButtonImage currently on that CommandButton
# Each row is keyed by the CommandButton name, because two buttons can share a placeholder
# (three sustainment buttons all point at SSRepair) yet need different icons.
$map = @(
  @('Ukr_Command_PurchaseScienceRecon',          'SAScout',            'ukr_sci_recon'),
  @('Ukr_Command_PurchaseScienceSustainment1',   'SSRepair',           'ukr_sci_repair'),
  @('Ukr_Command_PurchaseScienceDrone1',         'SAScout',            'ukr_sci_fpv'),
  @('Ukr_Command_PurchaseScienceTerritorialDefence', 'SURebel',        'ukr_sci_territorial'),
  @('Ukr_Command_PurchaseScienceSalvage',        'SSJunkRepair',       'ukr_sci_salvage'),
  @('Ukr_Command_PurchaseScienceMotorPool',      'SUScorpion',         'ukr_sci_motorpool'),
  @('Ukr_Command_PurchaseScienceDrone2',         'SABattleDrone',      'ukr_sci_relay'),
  @('Ukr_Command_PurchaseScienceDrone3',         'SABattleDrone',      'ukr_sci_fibre'),
  @('Ukr_Command_PurchaseScienceArtillery1',     'SAArtillery',        'ukr_sci_artillery'),
  @('Ukr_Command_PurchaseScienceArtillery2',     'SNInferno',          'ukr_sci_spg'),
  @('Ukr_Command_PurchaseScienceAmmo',           'SSAPShells',         'ukr_sci_ammo'),
  @('Ukr_Command_PurchaseScienceArmour',         'SSCompositeArmor',   'ukr_sci_armour'),
  @('Ukr_Command_PurchaseScienceEW',             'SSEMP',              'ukr_sci_ew'),
  @('Ukr_Command_PurchaseScienceCounterBattery', 'SSRadarVanScan',     'ukr_sci_counterbattery'),
  @('Ukr_Command_PurchaseScienceSustainment2',   'SSRepair',           'ukr_sci_repair1'),
  @('Ukr_Command_PurchaseScienceSustainment3',   'SSRepair',           'ukr_sci_repair2'),
  @('Ukr_Command_PurchaseScienceHimars',         'SSScudStorm',        'ukr_sci_himars'),
  @('Ukr_Command_PurchaseScienceAir',            'SNMig',              'ukr_sci_air'),
  @('Ukr_Command_PurchaseScienceDeepStrike2',    'SASpGunship',        'ukr_sci_deep2'),
  @('Ukr_Command_PurchaseScienceMobilise',       'SURebel',            'ukr_sci_mobilise'),
  @('Ukr_Command_UpgradeSalvage',                'SSJunkRepair',       'ukr_upg_salvage'),
  @('Ukr_Command_UpgradeAPShells',               'SSAPShells',         'ukr_upg_ap'),
  @('Ukr_Command_UpgradeReactiveArmour',         'SSCompositeArmor',   'ukr_upg_armour'),
  @('Ukr_Command_UpgradeCounterBattery',         'SSRadarVanScan',     'ukr_upg_cbt'),
  @('Ukr_Command_UpgradeFibreOptic',             'SAScout',            'ukr_upg_fibre'),
  @('Ukr_Command_UpgradeMiGArmour',              'SSMigArmor',         'ukr_upg_mig'),
  @('Ukr_Command_FieldRepair',                   'SSRepair',           'ukr_act_repair'),
  @('Ukr_Command_FieldRepairFromShortcut',       'SSRepair',           'ukr_act_repair'),
  @('Ukr_Command_ConstructUkrSpyDrone',          'SAScout',            'ukr_unit_recon'),
  @('Ukr_Command_ConstructUkrFPVDrone',          'SAScout',            'ukr_unit_fpv')
)

# ------------------------------------------------------------------ read our MappedImages
$ours = @{}
$texRefs = @{}
foreach ($f in (Get-ChildItem $ImageDir -Filter *.INI -File)) {
  $cur = $null
  foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
    $t = $line -replace '\s*;.*$', ''
    if ($t -match '^\s*MappedImage\s+([A-Za-z0-9_]+)\s*$') { $cur = $Matches[1]; $ours[$cur] = @{}; continue }
    if ($t -match '^\s*End\s*$') { $cur = $null; continue }
    if ($null -eq $cur) { continue }
    if ($t -match '^\s*Texture\s*=\s*(\S+)') { $ours[$cur]['Texture'] = $Matches[1] }
    if ($t -match '^\s*TextureWidth\s*=\s*(\d+)') { $ours[$cur]['TW'] = [int]$Matches[1] }
    if ($t -match '^\s*TextureHeight\s*=\s*(\d+)') { $ours[$cur]['TH'] = [int]$Matches[1] }
    if ($t -match '^\s*Coords\s*=\s*Left:(\d+)\s+Top:(\d+)\s+Right:(\d+)\s+Bottom:(\d+)') {
      $ours[$cur]['L'] = [int]$Matches[1]; $ours[$cur]['T'] = [int]$Matches[2]
      $ours[$cur]['R'] = [int]$Matches[3]; $ours[$cur]['B'] = [int]$Matches[4]
    }
  }
}
"our MappedImage blocks: $($ours.Count)"

# ------------------------------------------------------------------ read base names
$baseNames = New-Object System.Collections.Generic.HashSet[string]
if (Test-Path $BaseImageRoot) {
  $files = Get-ChildItem $BaseImageRoot -Recurse -Filter *.INI -File -ErrorAction SilentlyContinue
  foreach ($f in $files) {
    foreach ($line in [System.IO.File]::ReadLines($f.FullName)) {
      if ($line -match '^\s*MappedImage\s+([A-Za-z0-9_]+)') { [void]$baseNames.Add($Matches[1]) }
    }
  }
}
"base MappedImage names indexed: $($baseNames.Count)"

# ------------------------------------------------------------------ checks
$fail = 0
"`n=== check 1-4: every target name, texture and rect ==="
$seen = @{}
foreach ($row in $map) {
  $btn = $row[0]; $old = $row[1]; $new = $row[2]
  if ($seen.ContainsKey($new)) { continue }
  $seen[$new] = $true
  if (-not $ours.ContainsKey($new)) { "FAIL  missing MappedImage: $new"; $fail++; continue }
  $m = $ours[$new]
  foreach ($k in @('Texture', 'TW', 'TH', 'L', 'T', 'R', 'B')) {
    if (-not $m.ContainsKey($k)) { "FAIL  $new has no $k"; $fail++ }
  }
  $texPath = Join-Path $TexDir $m['Texture']
  if (-not (Test-Path $texPath)) { "FAIL  $new texture missing: $($m['Texture'])"; $fail++ }
  if ($m['R'] -gt $m['TW'] -or $m['B'] -gt $m['TH'] -or $m['L'] -lt 0 -or $m['T'] -lt 0) {
    "FAIL  $new rect $($m['L']),$($m['T'])-$($m['R']),$($m['B']) outside $($m['TW'])x$($m['TH'])"; $fail++
  }
  if ($m['R'] -le $m['L'] -or $m['B'] -le $m['T']) { "FAIL  $new rect is empty/inverted"; $fail++ }
  if ($baseNames.Contains($new)) { "FAIL  $new COLLIDES with a base-game MappedImage name"; $fail++ }
}
if ($fail -eq 0) { "PASS  $($seen.Count) target names: present, textured, in-bounds, non-colliding" }

# ------------------------------------------------------------------ apply
$btnFiles = Get-ChildItem $CmdDir -Filter *.ini -File | Where-Object { $_.Name -notlike '*.bak*' }
if ($Apply) {
  "`n=== applying ButtonImage repoints ==="
  foreach ($f in $btnFiles) {
    $lines = [System.IO.File]::ReadAllLines($f.FullName)
    $changed = 0
    $outLines = New-Object System.Collections.Generic.List[string]
    $curBtn = $null
    foreach ($ln in $lines) {
      $bare = $ln -replace '\s*;.*$', ''
      if ($bare -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $curBtn = $Matches[1]; $outLines.Add($ln); continue }
      if ($bare -match '^\s*End\s*$') { $curBtn = $null; $outLines.Add($ln); continue }
      if ($null -ne $curBtn -and $bare -match '^(\s*ButtonImage\s*=\s*)([A-Za-z0-9_]+)') {
        $prefix = $Matches[1]; $val = $Matches[2]
        $hitRow = $null
        foreach ($row in $map) { if ($row[0] -eq $curBtn -and $row[1] -eq $val) { $hitRow = $row; break } }
        if ($null -ne $hitRow) {
          $newLn = "$prefix$($hitRow[2])"
          if ($ln -match ';(.*)$') { $newLn = "$prefix$($hitRow[2])   ; art: $($hitRow[2])" }
          $outLines.Add($newLn); $changed++; continue
        }
      }
      $outLines.Add($ln)
    }
    if ($changed -gt 0) {
      New-Item -ItemType Directory -Force $BackupDir | Out-Null
      $bak = Join-Path $BackupDir ($f.Name + '.bak-sci')
      if (-not (Test-Path $bak)) { Copy-Item $f.FullName $bak }
      [System.IO.File]::WriteAllLines($f.FullName, $outLines, (New-Object System.Text.UTF8Encoding($false)))
      "applied $changed repoint(s) in $($f.Name)  (backup in mod\work\ui\superseded\button-backup)"
    }
  }
}

# ------------------------------------------------------------------ check 5: no blank squares
"`n=== check 5: every ButtonImage in the overlay resolves ==="
$missing = @()
$total = 0
foreach ($f in $btnFiles) {
  $curBtn = $null
  foreach ($ln in [System.IO.File]::ReadLines($f.FullName)) {
    $bare = $ln -replace '\s*;.*$', ''
    if ($bare -match '^\s*CommandButton\s+([A-Za-z0-9_]+)\s*$') { $curBtn = $Matches[1]; continue }
    if ($bare -match '^\s*End\s*$') { $curBtn = $null; continue }
    if ($bare -match '^\s*ButtonImage\s*=\s*([A-Za-z0-9_]+)') {
      $total++
      $v = $Matches[1]
      if (-not ($ours.ContainsKey($v) -or $baseNames.Contains($v))) {
        $missing += ("{0}: {1} -> {2}" -f $f.Name, $curBtn, $v)
      }
    }
  }
}
"ButtonImage lines scanned: $total"
if ($missing.Count -eq 0) {
  "PASS  every ButtonImage resolves (no blank faces)"
} else {
  "FAIL  $($missing.Count) unresolved:"
  foreach ($m in $missing) { "  $m" }
  $fail += $missing.Count
}

""
if ($fail -eq 0) { "RESULT: PASS"; exit 0 } else { "RESULT: $fail FAILURE(S)"; exit 1 }
