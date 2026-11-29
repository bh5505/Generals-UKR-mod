param(
  [string]$ModObj = 'mod\uk\Data\INI\Object',
  [string]$BaseIni = 'mod\work\INIZH\Data\INI'
)
$w = (Get-Location).Path
. (Join-Path $PSScriptRoot 'IniSource.ps1')
# The faction is split into Ukr-NNN_*.ini; resolve the layer rather than one retired filename.
# Reading the old single file used to yield an empty array and this tool printed "CLEAN" while
# auditing nothing at all - the classic no-op false green.
$f = Read-FactionIni (Join-Path $w $ModObj)
$text = ($f -join "`n")

# --- collect base+mod name sets ---
$baseFiles = Get-ChildItem (Join-Path $w $BaseIni) -Recurse -Filter *.ini
$baseText = ($baseFiles | ForEach-Object { Get-Content $_.FullName } | ForEach-Object { $_ })
$allIniText = $baseText + (Get-ChildItem (Join-Path $w 'mod\uk\Data\INI') -Recurse -Filter *.ini | ForEach-Object { Get-Content $_.FullName })

function InAny($name, $haystacks) {
  foreach ($h in $haystacks) {
    if ($h -match ('(?m)^[A-Za-z]+[A-Za-z]*\s+' + [regex]::Escape($name) + '\s*$')) { return $true }
  }
  return $false
}

$problems = @()

# 1. Sciences
$scis = [regex]::Matches($text, '(?m)^\s*(?:PrerequisiteSciences|Science)\s*=\s*(.+)$') | ForEach-Object { $_.Groups[1].Value } | ForEach-Object { ($_ -split '\s+') } | Where-Object { $_ }
$sciNames = $scis | Sort-Object -Unique
$sciHay = @()
$sciHay += @($allIniText | Where-Object { $_ -match '^Science\s' })   # all Science block headers in base+mod
"--- sciences referenced: $($sciNames.Count) ---"
foreach ($s in $sciNames) {
  $ok = $sciHay | Where-Object { $_ -match ('^Science\s+' + [regex]::Escape($s) + '\s*$') }
  if (-not $ok) { $problems += "SCIENCE MISSING: $s" }
}

# 2. SpecialPowerTemplate
$spows = [regex]::Matches($text, '(?m)^\s*SpecialPowerTemplate\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
$spowHay = @($allIniText | Where-Object { $_ -match '^SpecialPower\s' })
"--- special powers referenced: $($spows.Count) ---"
foreach ($s in $spows) {
  if ($s -eq 'None') { continue }
  $ok = $spowHay | Where-Object { $_ -match ('^SpecialPower\s+' + [regex]::Escape($s) + '\s*$') }
  if (-not $ok) { $problems += "SPECIALPOWER MISSING: $s" }
}

# 3. OCL
$ocls = [regex]::Matches($text, '(?m)^\s*(?:UpgradeOCL\s*=\s*(?:FINAL|INITIAL|MIDPOINT)?\s*(\S+)|OCL\s*=\s*(?:FINAL|INITIAL|MIDPOINT)?\s*(\S+))') | ForEach-Object { $_.Groups[1].Value + ' ' + $_.Groups[2].Value } | ForEach-Object { ($_ -split '\s+') } | Where-Object { $_ } | Sort-Object -Unique
$oclHay = @($allIniText | Where-Object { $_ -match '^ObjectCreationList\s' })
"--- OCLs referenced: $($ocls.Count) ---"
foreach ($s in $ocls) {
  if ($s -eq 'None') { continue }
  $ok = $oclHay | Where-Object { $_ -match ('^ObjectCreationList\s+' + [regex]::Escape($s) + '\s*$') }
  if (-not $ok) { $problems += "OCL MISSING: $s" }
}

# 4. CommandSet
$cs = [regex]::Matches($text, '(?m)^\s*CommandSet\s*=\s*([A-Za-z0-9_]+)\s*$') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
$csHay = @($allIniText | Where-Object { $_ -match '^CommandSet\s' })
"--- command sets referenced: $($cs.Count) ---"
foreach ($s in $cs) {
  $ok = $csHay | Where-Object { $_ -match ('^CommandSet\s+' + [regex]::Escape($s) + '\s*$') }
  if (-not $ok) { $problems += "COMMANDSET MISSING: $s" }
}

# 5. Object refs (HoleName, WorkerObjectName, GunshipTemplateName, ReferenceObject, Prerequisites Object=)
$objRefs = @()
$objRefs += [regex]::Matches($text, '(?m)^\s*HoleName\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value }
$objRefs += [regex]::Matches($text, '(?m)^\s*WorkerObjectName\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value }
$objRefs += [regex]::Matches($text, '(?m)^\s*GunshipTemplateName\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value }
$objRefs += [regex]::Matches($text, '(?m)^\s*ReferenceObject\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value }
$objRefs += [regex]::Matches($text, '(?m)^\s*Object\s*=\s*([A-Za-z0-9_ ]+)\s*$') | ForEach-Object { $_.Groups[1].Value } | ForEach-Object { $_ -split '\s+' } | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^[A-Za-z0-9_]+$' }
$objRefs += [regex]::Matches($text, '(?m)^\s*InitialPayload\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value }
$objRefs = @($objRefs | Where-Object { $_ } | Sort-Object -Unique)
$objHay = @($allIniText | Where-Object { $_ -match '^(Object|ObjectReskin)\s' })
"--- object refs: $($objRefs.Count) ---"
foreach ($s in $objRefs) {
  $ok = $objHay | Where-Object { $_ -match ('^(?:Object|ObjectReskin)\s+' + [regex]::Escape($s) + '\b') }
  if (-not $ok) { $problems += "OBJECT REF MISSING: $s" }
}

# 6. Armor / DamageFX / Locomotor
#
# EXCLUDED ON PURPOSE - this tool cannot resolve these correctly, and CheckReferences.ps1 can:
#   * `Locomotor = SET_NORMAL` is an engine ENUM token (SET_PANIC / SET_FREEFALL / SET_WANDER /
#     SET_TAXIING / SET_NORMAL_UPGRADED too), not a Locomotor object. There is no block to find.
#   * `Armor = BaseDefenseArmor` and friends are RETAIL-INHERITED names defined in the base game's
#     archive. This tool only scans our overlay, so every inherited name came back MISSING.
# Both classes produced nothing but false positives on every run.
foreach ($kind in @()) { }
"--- Armor/DamageFX/Locomotor refs: skipped (retail-inherited + enum tokens; CheckReferences.ps1 covers these) ---"

# 7. UpgradeCameo -> Upgrade blocks
$ups = [regex]::Matches($text, '(?m)^\s*UpgradeCameo\d\s*=\s*(\S+)') | ForEach-Object { $_.Groups[1].Value } | Where-Object { $_ -and $_ -ne 'NONE' -and $_ -ne 'None' } | Sort-Object -Unique
$upHay = @($allIniText | Where-Object { $_ -match '^Upgrade\s' })
"--- upgrade cameos: $($ups.Count) ---"
foreach ($s in $ups) {
  $ok = $upHay | Where-Object { $_ -match ('^Upgrade\s+' + [regex]::Escape($s) + '\s*$') }
  if (-not $ok) { $problems += "UPGRADE MISSING: $s" }
}

"==============================="
if ($problems.Count -eq 0) { "AUDIT CLEAN: all references resolve" } else { $problems }
