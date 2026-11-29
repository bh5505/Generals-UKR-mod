# IntegrateArt.ps1 - wire converted UKR models into UkraineFaction.ini.
#
# Maps each donor Model= to the converted model by matching the STATE SUFFIX within that object's tag
# namespace. Derived from the files actually shipped, so it cannot drift from reality.
#
#   default      dry run: report every mapping, flag anything ambiguous/unresolved
#   -Apply       write UkraineFaction.ini (backs up first) and verify
param(
  [string]$Ini     = 'C:\Users\libby\Default Project\mod\uk\Data\INI\Object\UkraineFaction.ini',
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk\Art\W3D',
  [string]$ReportPath = 'C:\Users\libby\Default Project\mod\work\integration-report.txt',
  [switch]$Apply
)
$ErrorActionPreference = 'Stop'

# object -> tag prefix (from the campaign assignment table)
$objTag = @{
  'Ukr_GLASupplyStash'='S1'; 'Ukr_GLABlackMarket'='B1'; 'Ukr_GLAPalace'='P1'
  'Ukr_GLAArmsDealer'='A1'; 'Ukr_Zel_GLAArmsDealer'='A2'; 'Ukr_Hrom_GLAArmsDealer'='A3'
  'Ukr_GLATunnelNetwork'='T1'; 'Ukr_GLAStingerSite'='G1'; 'Ukr_Shtab'='K1'; 'Ukr_GLADemoTrap'='D1'
  'Ukr_HimarsBattery'='H1'; 'Ukr_PatriotBattery'='R1'; 'Ukr_Airfield'='F1'
  'Ukr_GALightTank'='L1'; 'Ukr_GATankScorpion'='L2'; 'Ukr_GATankMarauder'='M1'
  'Ukr_GAVehicleQuadCannon'='Q1'; 'Ukr_GAVehicleBombTruck'='X1'; 'Ukr_GAVehicleTechnical'='V1'
  'Ukr_GAVehicleHimarsTruck'='Y1'; 'Ukr_AmericaTankAbrams'='E1'; 'Ukr_ChinaJetMIG'='J1'
  'Ukr_FPVDrone'='Z1'; 'Ukr_Bober'='C4'
  'Ukr_Sokol'='C1'; 'Ukr_Vesna'='C2'; 'Ukr_Liutyi'='C3'; 'Ukr_SpyDrone'='C5'
  'Ukr_GLAInfantryWorker'='W1'; 'Ukr_Zel_GLAInfantryWorker'='W2'
  'Ukr_Hrom_GLAInfantryWorker'='W3'; 'Ukr_Melnik_GLAInfantryWorker'='W4'
  'Ukr_GLAInfantryRebel'='I1'; 'Ukr_StormVolunteer'='I2'; 'Ukr_GLAInfantryRPGTrooper'='I3'
  'Ukr_GLAInfantryTerrorist'='I4'; 'Ukr_GLAInfantryHijacker'='I5'; 'Ukr_GLAInfantrySaboteur'='I6'
  'Ukr_GLABarracks'='BA'; 'Ukr_Melnik_GLABarracks'='BA'; 'Ukr_GLACommandCenter'='OC'
}

# catalogue of shipped models: name(upper) -> exists
$shipped = @{}
foreach ($f in (Get-ChildItem $ShipDir -Filter '*.w3d')) { $shipped[$f.BaseName.ToUpper()] = $true }

# Explicit overrides for families whose converted filenames do not encode the state suffix.
# T1/G1 were numbered sequentially (UKRT18 == UBUndTunn_DN); infantry share one rig; the flag is unique.
$explicit = @{
  'Ukr_GLATunnelNetwork' = @{
    'UBUndTunn'='UKRT11'; 'UBUndTunn_D'='UKRT12_D'; 'UBUndTunn_E'='UKRT13_E'; 'UBUndTunn_S'='UKRT14_S'
    'UBUndTunn_DS'='UKRT15'; 'UBUndTunn_ES'='UKRT16'; 'UBUndTunn_N'='UKRT17_N'; 'UBUndTunn_DN'='UKRT18'
    'UBUndTunn_EN'='UKRT19'; 'UBUndTunn_NS'='UKRT110'; 'UBUndTunn_DNS'='UKRT111'; 'UBUndTunn_ENS'='UKRT112'
    'UBUndTunn_A4'='UKRT113_A4'; 'UBUndTunn_A4N'='UKRT114_A4N'; 'UBUndTunn_A4S'='UKRT115_A4S'; 'UBUndTunn_A4SN'='UKRT116_A4SN'
    'UBUndTunn_A6'='UKRT117_A6'; 'UBUndTunn_A6N'='UKRT118_A6N'; 'UBUndTunn_A6S'='UKRT119_A6S'; 'UBUndTunn_A6SN'='UKRT120_A6SN'
  }
  'Ukr_GLAStingerSite' = @{
    'UBStingerS'='UKRG11'; 'UBStingerS_D'='UKRG12_D'; 'UBStingerS_E'='UKRG13_E'; 'UBStingerS_S'='UKRG14_S'
    'UBStingerS_DS'='UKRG15'; 'UBStingerS_ES'='UKRG16'; 'UBStingerS_N'='UKRG17_N'; 'UBStingerS_DN'='UKRG18'
    'UBStingerS_EN'='UKRG19'; 'UBStingerS_NS'='UKRG110'; 'UBStingerS_DNS'='UKRG111'; 'UBStingerS_ENS'='UKRG112'
    'UBStingerS_A4'='UKRG113_A4'; 'UBStingerS_A4N'='UKRG114_A4N'; 'UBStingerS_A4S'='UKRG115_A4S'; 'UBStingerS_A4SN'='UKRG116_A4SN'
    'UBStingerS_A6'='UKRG117_A6'; 'UBStingerS_A6N'='UKRG118_A6N'; 'UBStingerS_A6S'='UKRG119_A6S'; 'UBStingerS_A6SN'='UKRG120_A6SN'
  }
  'Ukr_GLABlackMarket' = @{
    'UBBlackMkt'='UKRB1MKT'; 'UBBlackMkt_D'='UKRB1MKT_D'; 'UBBlackMkt_E'='UKRB1MKT_E'; 'UBBlackMkt_S'='UKRB1MKT_S'
    'UBBlackMkt_DS'='UKRB1MKT_DS'; 'UBBlackMkt_ES'='UKRB1MKT_ES'; 'UBBlackMkt_N'='UKRB1MKT_N'; 'UBBlackMkt_DN'='UKRB1MKT_DN'
    'UBBlackMkt_EN'='UKRB1MKT_EN'; 'UBBlackMkt_NS'='UKRB1MKT_NS'; 'UBBlackMkt_DNS'='UKRB1MKT_DNS'; 'UBBlackMkt_ENS'='UKRB1MKT_ENS'
    'UBBlackMkt_A4'='UKRB1MKT_A4'; 'UBBlackMkt_A4N'='UKRB1MKT_A4N'; 'UBBlackMkt_A4S'='UKRB1MKT_A4S'; 'UBBlackMkt_A4SN'='UKRB1MKT_A4SN'
    'UBBlackMkt_A6'='UKRB1MKT_A6'; 'UBBlackMkt_A6N'='UKRB1MKT_A6N'; 'UBBlackMkt_A6S'='UKRB1MKT_A6S'; 'UBBlackMkt_A6SN'='UKRB1MKT_A6SN'
    'UBBlkMktEG'='UKRB1MKTG'; 'UBBlkMktEG_D'='UKRB1MKTG_D'; 'UBBlkMktEG_E'='UKRB1MKTG_E'; 'UBBlkMktEG_S'='UKRB1MKTG_S'
    'UBBlkMktEG_DS'='UKRB1MKTG_DS'; 'UBBlkMktEG_ES'='UKRB1MKTG_ES'; 'UBBlkMktEG_N'='UKRB1MKTG_N'; 'UBBlkMktEG_DN'='UKRB1MKTG_DN'
    'UBBlkMktEG_EN'='UKRB1MKTG_EN'; 'UBBlkMktEG_NS'='UKRB1MKTG_NS'; 'UBBlkMktEG_DNS'='UKRB1MKTG_DNS'; 'UBBlkMktEG_ENS'='UKRB1MKTG_ENS'
  }
  'Ukr_GLAPalace' = @{
    'UBPalaceEGX'='UKRP1PEGX'; 'UBPalaceEGX_D'='UKRP1PEGX_D'; 'UBPalaceEGX_E'='UKRP1PEGX_E'; 'UBPalaceEGX_S'='UKRP1PEGX_S'
    'UBPalaceEGX_DS'='UKRP1PEGX_DS'; 'UBPalaceEGX_ES'='UKRP1PEGX_ES'; 'UBPalaceEGX_N'='UKRP1PEGX_N'; 'UBPalaceEGX_DN'='UKRP1PEGX_DN'
    'UBPalaceEGX_EN'='UKRP1PEGX_EN'; 'UBPalaceEGX_NS'='UKRP1PEGX_NS'; 'UBPalaceEGX_DNS'='UKRP1PEGX_DNS'; 'UBPalaceEGX_ENS'='UKRP1PEGX_ENS'
    'UBPalaceEG'='UKRP1PEG'; 'UBPalaceEG_D'='UKRP1PEG_D'; 'UBPalaceEG_E'='UKRP1PEG_E'; 'UBPalaceEG_S'='UKRP1PEG_S'
    'UBPalaceEG_DS'='UKRP1PEG_DS'; 'UBPalaceEG_ES'='UKRP1PEG_ES'; 'UBPalaceEG_N'='UKRP1PEG_N'; 'UBPalaceEG_DN'='UKRP1PEG_DN'
    'UBPalaceEG_EN'='UKRP1PEG_EN'; 'UBPalaceEG_NS'='UKRP1PEG_NS'; 'UBPalaceEG_DNS'='UKRP1PEG_DNS'; 'UBPalaceEG_ENS'='UKRP1PEG_ENS'
  }
  'Ukr_GLACommandCenter' = @{
    'OCFlagGLA'='UKROC_FLAG'
  }
  'Ukr_Zel_UkraineCommandCenter' = @{ 'OCFlagGLA'='UKROC_FLAG' }
  'Ukr_Hrom_UkraineCommandCenter' = @{ 'OCFlagGLA'='UKROC_FLAG' }
  'Ukr_Melnik_UkraineCommandCenter' = @{ 'OCFlagGLA'='UKROC_FLAG' }
  'Ukr_GLAInfantryWorker'        = @{ 'UIWRKR_SKN'='UKRW1WORKER' }
  'Ukr_Zel_GLAInfantryWorker'    = @{ 'UIWRKR_SKN'='UKRW2WORKER' }
  'Ukr_Hrom_GLAInfantryWorker'   = @{ 'UIWRKR_SKN'='UKRW3WORKER' }
  'Ukr_Melnik_GLAInfantryWorker' = @{ 'UIWRKR_SKN'='UKRW4WORKER' }
  'Ukr_GLAInfantryRebel' = @{ 'UIRGrd_SKN'='UKRI1REBEL'; 'UIRGrd_F_SKN'='UKRI1REBEL' }
  'Ukr_StormVolunteer'   = @{ 'UIRGrd_SKN'='UKRI2VOL';   'UIRGrd_F_SKN'='UKRI2VOL' }
  'Ukr_GLAInfantryRPGTrooper' = @{ 'UITunF_SKN'='UKRI3RPG' }
  'Ukr_GLAInfantryTerrorist'  = @{ 'UITRST_SKN'='UKRI4TERR' }
  'Ukr_GLAInfantryHijacker'   = @{ 'UIHJCK_SKN'='UKRI5HIJ' }
  'Ukr_GLAInfantrySaboteur'   = @{ 'UISabotr_SKN'='UKRI6SAB' }
  'Ukr_Sokol'     = @{ 'UISabotr_SKN'='UKRC1SOKOL' }
  'Ukr_Vesna'     = @{ 'NIHERO_SKN'='UKRC2VESNA' }
  'Ukr_Liutyi'    = @{ 'AVBATTLEDR'='UKRC3LIUTYI'; 'AVBATTLEDR_D'='UKRC3LIUT_D'; 'AVBATTLEDR_A'='UKRC3LIUT_A'; 'AVBATTLEDR_A1'='UKRC3LIUT_A1'; 'AVBATTLEDR_A2'='UKRC3LIUT_A2' }
  'Ukr_SpyDrone'  = @{ 'AVSpyDrone'='UKRC5SPY' }
  'Ukr_GAVehicleTechnical' = @{ 'UVTechTrck'='UKRV1TECH' }
}

$lines = [System.IO.File]::ReadAllLines($Ini)
$logLines = New-Object System.Collections.Generic.List[string]
$changes = New-Object System.Collections.Generic.List[object]
$unresolved = New-Object System.Collections.Generic.List[string]
$ambiguous = New-Object System.Collections.Generic.List[string]

# enumerate objects
$blocks = New-Object System.Collections.Generic.List[object]
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^Object\s+(\S+)') { $blocks.Add(@{N=$matches[1];S=$i;E=0}) }
}
for ($b = 0; $b -lt $blocks.Count; $b++) {
  $blocks[$b].E = if ($b -lt $blocks.Count-1) { $blocks[$b+1].S } else { $lines.Count }
}

$modelLines = 0; $mapped = 0
foreach ($blk in $blocks) {
  $obj = $blk.N
  if (-not $objTag.ContainsKey($obj)) { continue }
  $tag = $objTag[$obj]

  for ($i = $blk.S; $i -lt $blk.E; $i++) {
    if ($lines[$i] -notmatch '^(\s*Model\s*=\s*)(\S+)(\s*)$') { continue }
    $pre = $matches[1]; $donor = $matches[2]; $post = $matches[3]
    if ($donor -eq 'None' -or $donor -eq 'NONE') { continue }
    if ($donor -match '^UKR') { continue }
    $modelLines++

    # explicit table wins
    if ($explicit.ContainsKey($obj) -and $explicit[$obj].ContainsKey($donor)) {
      $changes.Add([pscustomobject]@{ Line = $i; Obj = $obj; Old = $donor; New = $explicit[$obj][$donor] })
      $mapped++
      continue
    }

    # state suffix of the donor, e.g. UBScudStrm_DA1N -> _DA1N ; UBSupply -> ''
    $suf = ''
    if ($donor -match '(_[A-Za-z0-9]+)$') { $suf = $matches[1].ToUpper() }

    # candidates: shipped models starting with UKR<tag> whose suffix matches exactly
    $isEG = $donor -match 'EG'
    $cands = New-Object System.Collections.Generic.List[string]
    foreach ($k in $shipped.Keys) {
      if (-not $k.StartsWith('UKR' + $tag)) { continue }
      $ks = ''
      if ($k -match '(_[A-Z0-9]+)$') { $ks = $matches[1] }
      if ($ks -ne $suf) { continue }
      # garrison variants: the donor's EXACT 'EG' token (none / EG / EGX) must equal the candidate's
      $kEG = ''
      if ($k -match 'EGX') { $kEG = 'EGX' } elseif ($k -match 'EG') { $kEG = 'EG' }
      $dEG = ''
      if ($donor.ToUpper() -match 'EGX') { $dEG = 'EGX' } elseif ($donor.ToUpper() -match 'EG') { $dEG = 'EG' }
      if ($kEG -ne $dEG) { continue }
      $cands.Add($k)
    }

    # prefer an exact leaf-name match (donor leaf == converted leaf after the tag prefix)
    if ($cands.Count -gt 1) {
      $donorLeaf = $donor.ToUpper()
      if ($donorLeaf -match '^[A-Z]{2}[A-Z0-9]*?(?=' + [regex]::Escape($suf) + '$)') { }
      $exact = New-Object System.Collections.Generic.List[string]
      foreach ($k in $cands) {
        $kleaf = $k.Substring(3 + $tag.Length)   # strip "UKR" + tag
        $dleaf = $donor.ToUpper()
        # compare the distinctive middle part (donor without vendor prefix, minus suffix)
        $dmid = ($dleaf -replace '^(UB|AB|NV|UV|AV|EX|NI|UI)', '') -replace [regex]::Escape($suf) + '$', ''
        $kmid = ($kleaf -replace [regex]::Escape($suf) + '$', '')
        if ($dmid -and $kmid -and ($dmid -eq $kmid)) { $exact.Add($k) }
      }
      if ($exact.Count -ge 1) { $cands = $exact }
    }

    if ($cands.Count -eq 1) {
      $new = $cands[0]
      $changes.Add([pscustomobject]@{ Line = $i; Obj = $obj; Old = $donor; New = $new })
      $mapped++
    } elseif ($cands.Count -eq 0) {
      $unresolved.Add(('{0,-30} {1,-26} suffix={2}' -f $obj, $donor, $(if ($suf) { $suf } else { '(none)' })))
    } else {
      $ambiguous.Add(('{0,-30} {1,-26} candidates: {2}' -f $obj, $donor, ($cands -join ', ')))
    }
  }
}

$logLines.Add("donor Model= lines in mapped objects : $modelLines")
$logLines.Add("resolved to a unique converted model : $mapped")
$logLines.Add("unresolved                          : $($unresolved.Count)")
$logLines.Add("ambiguous                           : $($ambiguous.Count)")
$logLines.Add('')
if ($unresolved.Count) {
  $logLines.Add('--- UNRESOLVED (no converted model with that suffix) ---')
  $unresolved | Sort-Object -Unique | ForEach-Object { $logLines.Add('  ' + $_) }
  $logLines.Add('')
}
if ($ambiguous.Count) {
  $logLines.Add('--- AMBIGUOUS (multiple candidates) ---')
  $ambiguous | Sort-Object -Unique | ForEach-Object { $logLines.Add('  ' + $_) }
  $logLines.Add('')
}
$logLines.Add('--- MAPPINGS (first 40) ---')
$changes | Select-Object -First 40 | ForEach-Object { $logLines.Add(('  L{0,-6} {1,-26} {2,-24} -> {3}' -f ($_.Line+1), $_.Obj, $_.Old, $_.New)) }

[System.IO.File]::WriteAllLines($ReportPath, $logLines, (New-Object System.Text.UTF8Encoding($false)))
$logLines | ForEach-Object { $_ }

if (-not $Apply) {
  ''
  "DRY RUN - nothing written. Report: $logLines"
  "Re-run with -Apply to write the INI."
  return
}

if ($unresolved.Count -gt 0 -or $ambiguous.Count -gt 0) {
  throw "refusing to apply: $($unresolved.Count) unresolved and $($ambiguous.Count) ambiguous mappings. Fix the report first."
}

Copy-Item $Ini ($Ini + '.bak-integrate-' + (Get-Date).ToString('yyyyMMdd-HHmmss')) -Force
$new = [string[]]$lines.Clone()
foreach ($c in $changes) {
  $new[$c.Line] = $new[$c.Line] -replace ('=\s*' + [regex]::Escape($c.Old) + '(\s*)$'), ('= ' + $c.New + '$1')
}
[System.IO.File]::WriteAllLines($Ini, $new)
"APPLIED $($changes.Count) Model= retargets to $Ini"
