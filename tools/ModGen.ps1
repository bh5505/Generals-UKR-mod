#requires -Version 5.1
# ModGen.ps1 - Ukraine 4th-faction INI generator (architect v2)
# Reads:  mod/work/INIZH/Data/INI (base, read-only), mod/mapping.tsv, mod/tweaks.tsv, mod/uk/Data/INI/CommandButton/UkraineHandwrittenButtons.ini
# Writes: mod/uk/Data/INI/{Object/UkraineFaction.ini, UkraineCommandSet.ini, UkraineCommandButton.ini, UkraineSpecialPower.ini, UkraineOCL.ini, UkraineControlBarScheme.ini}
#         mod/gen-report.txt
# Hand-written blocks (UkraineHandwritten.ini) are NOT generated or clone-processed here; verification counts them as defined.
$ErrorActionPreference = 'Stop'

$root       = 'C:\Users\libby\Default Project'
$baseDir    = Join-Path $root 'mod\work\INIZH\Data\INI'
$outDir     = Join-Path $root 'mod\uk\Data\INI'
$objDir     = Join-Path $outDir 'Object'
$mapFile    = Join-Path $root 'mod\mapping.tsv'
$tweakFile  = Join-Path $root 'mod\tweaks.tsv'
$hwFile     = Join-Path $outDir 'CommandButton\UkraineHandwrittenButtons.ini'
$reportFile = Join-Path $root 'mod\gen-report.txt'
$latin1     = [System.Text.Encoding]::GetEncoding(28591)

$errors  = New-Object System.Collections.Generic.List[string]
$notes   = New-Object System.Collections.Generic.List[string]
$noops   = New-Object System.Collections.Generic.List[string]
$derived = New-Object System.Collections.Generic.List[string]
$reportE = New-Object System.Collections.Generic.List[string]   # v2 (e): cloned buttons whose Object= is outside output+base

function Read-Latin1([string]$p) { return $latin1.GetString([System.IO.File]::ReadAllBytes($p)) }
function Write-Latin1([string]$p, [string[]]$lines) {
  $dir = Split-Path $p -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  $text = ($lines -join "`r`n") + "`r`n"
  [System.IO.File]::WriteAllBytes($p, $latin1.GetBytes($text))
}

# ---------------------------------------------------------------- 1. index base INIs (first-wins)
# headers may carry leading whitespace (base quirk, e.g. '  CommandButton Command_PurchaseScienceRebelAmbush2');
# block terminator = End line at the SAME indent as the header (col-0 headers -> col-0 End, as before)
$TYPES = @('Object','ObjectReskin','CommandSet','CommandButton','SpecialPower','Science','PlayerTemplate','ControlBarScheme','ObjectCreationList','Upgrade')
$index = @{}
$baseFileOf = @{}
$baseFiles = Get-ChildItem $baseDir -Recurse -File | Sort-Object FullName
foreach ($f in $baseFiles) {
  $lines = (Read-Latin1 $f.FullName) -split "`r`n|`n|`r"
  $rel = $f.FullName.Substring($baseDir.Length + 1)
  $i = 0
  while ($i -lt $lines.Count) {
    $l = $lines[$i]
    $type = $null
    $hIndent = 0
    foreach ($t in $TYPES) {
      if ($l -match ('^[ \t]*' + [regex]::Escape($t) + '[ \t]+(\S+)')) {
        $afterType = $l.TrimStart().Substring($t.Length).TrimStart()
        if (-not $afterType.StartsWith('=')) { $type = $t; $hIndent = $l.Length - $l.TrimStart().Length }
        break
      }
    }
    if (-not $type) { $i++; continue }
    $rest = $l.TrimStart().Substring($type.Length).Trim()
    $name = ($rest -split '[ \t]+')[0]
    # base quirk: some blocks have an indented header but a column-0 End (e.g. RebelAmbush2).
    # terminator = End/END at any indent <= header indent (col-0 headers -> col-0 End only, as before)
    $endRe = '^[ \t]{0,' + $hIndent + '}(End|END)[ \t]*$'
    $j = $i + 1
    while ($j -lt $lines.Count) { if ($lines[$j] -match $endRe) { break }; $j++ }
    if ($j -ge $lines.Count) { $j = $lines.Count - 1 }
    $key = "$type|$name"
    if (-not $index.ContainsKey($key)) { $index[$key] = @($lines[$i..$j]); $baseFileOf[$key] = $rel }
    $i = $j + 1
  }
}
$notes.Add("Indexed $($baseFiles.Count) base files -> $($index.Count) blocks.")

# ---------------------------------------------------------------- 2. mapping
$map = @()
$mapLineNo = 0
foreach ($ln in (Read-Latin1 $mapFile) -split "`r`n|`n|`r") {
  $mapLineNo++
  if ($ln -match '^\s*(;|$)') { continue }
  $p = $ln -split "`t"
  if ($p.Count -lt 3) { $errors.Add("mapping line ${mapLineNo}: expected 3 tab-separated fields"); continue }
  $map += ,@($p[0].Trim(), $p[1].Trim(), $p[2].Trim())
}
$tokensByOld = @{}
foreach ($m in $map) {
  if (-not $tokensByOld.ContainsKey($m[1])) { $tokensByOld[$m[1]] = [System.Collections.Generic.List[string]]::new() }
  $tokensByOld[$m[1]].Add($m[2])
}
$tokenOrder = @($tokensByOld.Keys | Sort-Object { -($_.Length) })
$tokenPatterns = @{}
foreach ($tok in $tokenOrder) { $tokenPatterns[$tok] = [regex]::new('(?<!\w)' + [regex]::Escape($tok) + '(?!\w)') }
function Resolve-Token([string]$old, [string]$target) {
  foreach ($n in $tokensByOld[$old]) { if ($n -eq $target) { return $n } }   # identity case
  return $tokensByOld[$old][0]                                                # first row = shared default
}

# ---------------------------------------------------------------- 3. auto-clone button set
$FORCE = @('Command_ScudStorm','Command_ScudStormFromShortcut','Command_Ambush','Command_AmbushFromShortcut',
           'Command_SpySatelliteScan','Command_SpySatelliteScanFromShortcut','Command_SpectreGunship','Command_SpectreGunshipFromShortcut',
           'Command_ConstructChinaInfantryBlackLotus','Command_ConstructAmericaAirfield','Command_ConstructAmericaPatriotBattery')
$SKIP  = @('Command_ConstructGLAInfantryJarmenKell')
$sharedExact = @('Command_Sell','Command_AttackMove','Command_Stop','Command_Guard','Command_DisarmMinesAtPosition','Command_UpgradeGLAWorkerFakeCommandSet')
$cloneSet = @{}
$cloneOrder = [System.Collections.Generic.List[string]]::new()
function Consider-Button([string]$b) {
  if ($SKIP -contains $b) { return }
  if ($b.Contains('PurchaseScience') -or $b.Contains('SetRallyPoint')) { return }
  if ($sharedExact -contains $b) { return }
  if ($b.StartsWith('Command_Upgrade')) { return }
  if (-not $cloneSet.ContainsKey($b)) { $cloneSet[$b] = $true; $cloneOrder.Add($b) }
}
foreach ($m in $map) {
  if ($m[0] -ne 'CS') { continue }
  $key = "CommandSet|$($m[1])"
  if (-not $index.ContainsKey($key)) { continue }   # missing base CS (hole CS stub) - nothing to scan
  foreach ($ln in $index[$key]) {
    if ($ln -match '^\s*\d+\s*=\s*(\w+)\s*$') {
      $b = $Matches[1]
      if ($b.StartsWith('Command_Construct') -or $b.EndsWith('FromShortcut') -or ($FORCE -contains $b)) { Consider-Button $b }
    }
  }
}
foreach ($b in $FORCE) { Consider-Button $b }
$notes.Add("Auto-clone button set: $($cloneOrder.Count) buttons (scan of CS sources + force list - shared/SKIP).")

# ---------------------------------------------------------------- 4. tweaks
$tweaks = @()
$tweakLineNo = 0
foreach ($ln in (Read-Latin1 $tweakFile) -split "`r`n|`n|`r") {
  $tweakLineNo++
  if ($ln -match '^\s*(;|$)') { continue }
  $p = $ln -split "`t"
  $d = @{}
  $d['op'] = $p[0].Trim()
  $d['target'] = $p[1].Trim()
  switch ($d['op']) {
    'LINE'       { if ($p.Count -lt 4) { $errors.Add("tweaks line ${tweakLineNo}: LINE needs 4 fields"); continue }; $d['re'] = $p[2]; $d['repl'] = $p[3] }
    'SCOPE'      { if ($p.Count -lt 5) { $errors.Add("tweaks line ${tweakLineNo}: SCOPE needs 5 fields"); continue }; $d['scope'] = $p[2]; $d['re'] = $p[3]; $d['repl'] = $p[4] }
    'DELMOD'     { if ($p.Count -lt 3) { $errors.Add("tweaks line ${tweakLineNo}: DELMOD needs 3 fields"); continue }; $d['tag'] = $p[2] }
    'DELETELINE' { if ($p.Count -lt 3) { $errors.Add("tweaks line ${tweakLineNo}: DELETELINE needs 3 fields"); continue }; $d['re'] = $p[2] }
    'INSERT'     { if ($p.Count -lt 5) { $errors.Add("tweaks line ${tweakLineNo}: INSERT needs 5 fields"); continue }; $d['mode'] = $p[2]; $d['anchor'] = $p[3]; $d['content'] = ($p[4] -replace '\\n', "`n") }
    'OVERRIDE'   { if ($p.Count -lt 4) { $errors.Add("tweaks line ${tweakLineNo}: OVERRIDE needs 4 fields"); continue }; $d['token'] = $p[2]; $d['repl'] = $p[3] }
    default { $op = $d['op']; $errors.Add("tweaks line ${tweakLineNo} - unknown op '$op'") }
  }
  $tweaks += ,$d
}
$tweaksByTarget = @{}
$seq = 0
foreach ($d in $tweaks) {
  if (-not $tweaksByTarget.ContainsKey($d['target'])) { $tweaksByTarget[$d['target']] = [System.Collections.Generic.List[object]]::new() }
  $d['seq'] = $seq; $seq++
  $tweaksByTarget[$d['target']].Add($d)
}

function Apply-Tweaks([string[]]$lines, [string]$target, [System.Collections.Generic.List[object]]$tl) {
  $al = [System.Collections.ArrayList]::new($lines)
  # phase 1: OVERRIDE (after mapping replacement, before other tweaks), file order
  foreach ($d in $tl) {
    if ($d['op'] -ne 'OVERRIDE') { continue }
    $pat = '(?<!\w)' + [regex]::Escape($d['token']) + '(?!\w)'
    $hits = 0
    for ($k = 0; $k -lt $al.Count; $k++) {
      $cnt = [regex]::Matches($al[$k], $pat).Count
      if ($cnt -gt 0) { $al[$k] = [regex]::Replace($al[$k], $pat, [regex]::Escape($d['repl'])); $hits += $cnt }
    }
    if ($hits -eq 0) { $noops.Add("OVERRIDE $target token='$($d['token'])' (no post-engine occurrence)") }
  }
  # phase 2: everything else, file order
  foreach ($d in $tl) {
    if ($d['op'] -eq 'OVERRIDE') { continue }
    switch ($d['op']) {
      'LINE' {
        $done = $false
        for ($k = 0; $k -lt $al.Count; $k++) {
          if ($al[$k] -match $d['re']) { $al[$k] = [regex]::Replace($al[$k], $d['re'], $d['repl']); $done = $true; break }
        }
        if (-not $done) { $noops.Add("LINE $target /$($d['re'])/ (no match)") }
      }
      'SCOPE' {
        $start = -1
        for ($k = 0; $k -lt $al.Count; $k++) { if ($al[$k] -match $d['scope']) { $start = $k; break } }
        if ($start -lt 0) { $noops.Add("SCOPE $target scope=/$($d['scope'])/ (not found)"); break }
        $end = $al.Count
        for ($k = $start + 1; $k -lt $al.Count; $k++) {
          if ($al[$k] -match '^\s{2}End\s*$' -or $al[$k] -match '^\s{2}Behavior\s*=') { $end = $k; break }
        }
        $done = $false
        for ($k = $start + 1; $k -lt $end; $k++) {
          if ($al[$k] -match $d['re']) { $al[$k] = [regex]::Replace($al[$k], $d['re'], $d['repl']); $done = $true }
        }
        if (-not $done) { $noops.Add("SCOPE $target line=/$($d['re'])/ (no match in region)") }
      }
      'DELMOD' {
        $start = -1
        for ($k = 0; $k -lt $al.Count; $k++) { if ($al[$k] -match ('^\s*Behavior\s*=.*' + [regex]::Escape($d['tag']) + '\s*$')) { $start = $k; break } }
        if ($start -lt 0) { $noops.Add("DELMOD $target $($d['tag']) (not found)"); break }
        $end = -1
        for ($k = $start + 1; $k -lt $al.Count; $k++) { if ($al[$k] -match '^\s{2}End\s*$') { $end = $k; break } }
        if ($end -lt 0) { $errors.Add("DELMOD $target $($d['tag']): no closing End"); break }
        $al.RemoveRange($start, $end - $start + 1)
      }
      'DELETELINE' {
        $hits = 0
        for ($k = $al.Count - 1; $k -ge 0; $k--) { if ($al[$k] -match $d['re']) { $al.RemoveAt($k); $hits++ } }
        if ($hits -eq 0) { $noops.Add("DELETELINE $target /$($d['re'])/ (no match)") }
      }
      'INSERT' {
        $idx = -1
        for ($k = 0; $k -lt $al.Count; $k++) { if ($al[$k] -match $d['anchor']) { $idx = $k; break } }
        if ($idx -lt 0) { $noops.Add("INSERT $target $($d['mode']) /$($d['anchor'])/ (anchor not found)"); break }
        $contentLines = @($d['content'] -split "`n")
        $at = $idx
        if ($d['mode'] -eq 'AFTER') { $at = $idx + 1 }
        foreach ($c in $contentLines) { $al.Insert($at, $c); $at++ }
      }
    }
  }
  return ,$al.ToArray()
}

function Apply-NameEngine([string[]]$lines, [string]$target) {
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($l in $lines) {
    foreach ($tok in $tokenOrder) {
      # a block must never rename its own identity: when $tok -eq $target it is only present as this
      # block's own name (just header-rewritten), and Resolve-Token would otherwise map it to the
      # FIRST derived clone of that name (e.g. base worker CS header -> Zel worker set name)
      if ($tok -eq $target) { continue }
      if (-not $l.Contains($tok)) { continue }
      $r = Resolve-Token $tok $target
      if ($r -eq $tok) { continue }
      $l = $tokenPatterns[$tok].Replace($l, [regex]::Escape($r))
    }
    $out.Add($l)
  }
  return ,$out.ToArray()
}

# ---------------------------------------------------------------- 5. process mapping rows (file order)
$final = @{}
$finalType = @{}
$subst = @{}
$subst['GLAInfantryRPGTrooper'] = 'GLAInfantryTunnelDefender'   # base button builds TunnelDefender; no object named GLAInfantryRPGTrooper in base
$subst['GLAInfantryAngryMob']   = 'GLAInfantryAngryMobNexus'    # base button builds AngryMobNexus (spawner)
$cbsSide = @{}
$cbsSide['GLA'] = 'Ukraine'
$cbsSide['GLAToxinGeneral'] = 'UkraineZelenskyy'
$cbsSide['GLAStealthGeneral'] = 'UkraineHrom'
$cbsSide['GLADemolitionGeneral'] = 'UkraineMelnyk'
# mapping type prefix -> index type name(s)
$indexTypes = @{}
$indexTypes['OBJ'] = @('Object','ObjectReskin')
$indexTypes['CS']  = @('CommandSet')
$indexTypes['PWR'] = @('SpecialPower')
$indexTypes['OCL'] = @('ObjectCreationList')
$indexTypes['CBS'] = @('ControlBarScheme')

foreach ($m in $map) {
  $type = $m[0]; $old = $m[1]; $new = $m[2]
  if ($final.ContainsKey($new)) { $errors.Add("mapping: duplicate NEW '$new'"); continue }
  $srcLines = $null; $srcName = $null; $found = $false
  # NOTE: build candidate keys via plain concatenation into a variable first -
  # this PS 5.1.26100 build collapses @('lit' + $x, ...) array literals into a single joined string
  foreach ($it in $indexTypes[$type]) {
    $lk2 = $it + '|' + $old
    if ($index.ContainsKey($lk2)) { $srcLines = $index[$lk2]; $srcName = $old; $found = $true; break }
  }
  if (-not $found -and $type -eq 'OBJ' -and $subst.ContainsKey($old)) {
    $real = $subst[$old]
    $notes.Add("SUBSTITUTION: '$old' has no base block; closest match '$real' used (button '$old' actually builds '$real' in base).")
    $lk2 = 'Object|' + $real
    if ($index.ContainsKey($lk2)) { $srcLines = $index[$lk2]; $srcName = $real; $found = $true }
  }
  if (-not $found -and $final.ContainsKey($old)) {
    $srcLines = $final[$old]; $srcName = $old; $found = $true
    $derived.Add("$new  <=  derived from earlier target '$old' (its FINAL text, post-tweaks)")
  }
  if (-not $found -and $type -eq 'CS') {
    $notes.Add("STUB: no base CommandSet named '$old' exists (base holes have NO CommandSet; rebuild comes from RebuildHoleBehavior + hole Prerequisites). Empty stub CS '$new' generated so the mapping row resolves.")
    $srcLines = @("CommandSet $new", "End"); $srcName = $old; $found = $true
  }
  if (-not $found) { $errors.Add("mapping: no source for $type|$old (target '$new')"); continue }

  $lines = @($srcLines)
  $ft = $lines[0].Trim() -split '[ \t]+'
  if ($ft.Count -ge 3) { $tail = $ft[2..($ft.Count - 1)] -join ' '; $lines[0] = "$($ft[0]) $new $tail" }
  else { $lines[0] = "$($ft[0]) $new" }

  if ($type -ne 'CBS') { $lines = Apply-NameEngine $lines $new }

  if ($type -eq 'OBJ') {
    for ($k = 0; $k -lt $lines.Count; $k++) {
      if ($lines[$k] -match '^(\s*Side\s*=\s*)(GLA|America|China)(\s*;[^\r\n]*)?$') {
        $lines[$k] = [regex]::Replace($lines[$k], '(^(\s*Side)\s*=\s*)(GLA|America|China)(\s*;[^\r\n]*)?$', '$1Ukraine$4')
      }
    }
  }
  if ($type -eq 'CBS') {
    for ($k = 0; $k -lt $lines.Count; $k++) {
      if ($lines[$k] -match '^(\s*)Side\s+(GLA\w*)\s*$') {
        $s = $Matches[2]
        if ($cbsSide.ContainsKey($s)) { $lines[$k] = $Matches[1] + 'Side ' + $cbsSide[$s] }
      }
    }
  }
  if ($type -eq 'CS') {
    for ($k = 0; $k -lt $lines.Count; $k++) {
      if ($lines[$k] -match '^\s*\d+\s*=\s*(\w+)\s*$') {
        $b = $Matches[1]
        if ($cloneSet.ContainsKey($b)) {
          $lines[$k] = [regex]::Replace($lines[$k], '(?<!\w)' + [regex]::Escape($b) + '(?!\w)', 'Ukr_' + [regex]::Escape($b))
        }
      }
    }
  }

  $tl = $null
  if ($tweaksByTarget.ContainsKey($new)) { $tl = $tweaksByTarget[$new] }
  if ($tl -ne $null) { $lines = Apply-Tweaks $lines $new $tl }

  $final[$new] = $lines
  $finalType[$new] = $type
}

# ---------------------------------------------------------------- 6. auto-cloned buttons
$btnFinal = @{}
foreach ($b in $cloneOrder) {
  $new = 'Ukr_' + $b
  if (-not $index.ContainsKey("CommandButton|$b")) { $errors.Add("auto-clone: base CommandButton '$b' not found"); continue }
  $lines = @($index["CommandButton|$b"])
  $lines[0] = 'CommandButton ' + $new
  $lines = Apply-NameEngine $lines $new
  $tl = $null
  if ($tweaksByTarget.ContainsKey($new)) { $tl = $tweaksByTarget[$new] }
  if ($tl -ne $null) { $lines = Apply-Tweaks $lines $new $tl }
  $btnFinal[$new] = $lines
}

# ---------------------------------------------------------------- 7. assemble output files
function Header([string]$purpose) {
  return @(
    "; Ukraine faction: $purpose",
    "; Generated by ModGen (tools/ModGen.ps1) from base INI clones per mod/mapping.tsv + mod/tweaks.tsv (architect v2)",
    "; Source build: TheSuperHackers/GeneralsGameCode weekly-2026-11-20 (read-only base: mod/work/INIZH)"
  )
}

# PS 5.1.26100 build bug: @(literal, @(nested)) / @('lit' + $x, ...) array literals collapse into one joined string.
# Group lists are therefore top-level plain-literal variables; the outer list holds variable references.
$gBuildings = @('Ukr_GLAHoleBase','Ukr_Zel_GLAHoleBase','Ukr_Hrom_GLAHoleBase','Ukr_Melnik_GLAHoleBase',
  'Ukr_GLACommandCenter','Ukr_GLAHoleCommandCenter',
  'Ukr_Zel_UkraineCommandCenter','Ukr_Zel_GLAHoleCommandCenter',
  'Ukr_Hrom_UkraineCommandCenter','Ukr_Hrom_GLAHoleCommandCenter',
  'Ukr_Melnik_UkraineCommandCenter','Ukr_Melnik_GLAHoleCommandCenter',
  'Ukr_GLABarracks','Ukr_GLAHoleBarracks','Ukr_Melnik_GLABarracks','Ukr_Melnik_GLAHoleBarracks',
  'Ukr_GLAPalace','Ukr_GLAHolePalace',
  'Ukr_GLAArmsDealer','Ukr_GLAHoleArmsDealer','Ukr_Zel_GLAArmsDealer','Ukr_Zel_GLAHoleArmsDealer','Ukr_Hrom_GLAArmsDealer','Ukr_Hrom_GLAHoleArmsDealer',
  'Ukr_GLASupplyStash','Ukr_GLAHoleSupplyStash','Ukr_GLABlackMarket','Ukr_GLAHoleBlackMarket',
  'Ukr_GLATunnelNetwork','Ukr_GLAHoleTunnelNetwork','Ukr_GLAStingerSite','Ukr_GLAHoleStingerSite','Ukr_GLADemoTrap','Ukr_GLAHoleDemoTrap',
  'Ukr_HimarsBattery','Ukr_GLAHoleHimars','Ukr_PatriotBattery','Ukr_Airfield')
$gWorker = @('Ukr_GLAInfantryWorker','Ukr_Zel_GLAInfantryWorker','Ukr_Hrom_GLAInfantryWorker','Ukr_Melnik_GLAInfantryWorker')
$gInfantry = @('Ukr_GLAInfantryRebel','Ukr_StormVolunteer','Ukr_GLAInfantryRPGTrooper','Ukr_GLAInfantryTerrorist','Ukr_GLAInfantryAngryMob','Ukr_GLAInfantryHijacker','Ukr_GLAInfantrySaboteur','Ukr_Sokol','Ukr_Vesna')
$gVehicles = @('Ukr_GALightTank','Ukr_GATankMarauder','Ukr_GATankScorpion','Ukr_GAVehicleQuadCannon','Ukr_GAVehicleBombTruck','Ukr_GAVehicleTechnical','Ukr_GAVehicleHimarsTruck','Ukr_AmericaTankAbrams','Ukr_Shtab')
$gAir = @('Ukr_ChinaJetMIG','Ukr_FPVDrone','Ukr_Bober','Ukr_SpyDrone','Ukr_Liutyi')
$objGroupNames = @('buildings','worker','infantry','vehicles','air')
$objGroups = @($gBuildings, $gWorker, $gInfantry, $gVehicles, $gAir)
$objMapped = [System.Collections.Generic.List[string]]::new()
foreach ($m in $map) { if ($m[0] -eq 'OBJ') { $objMapped.Add($m[2]) } }
$objGrouped = [System.Collections.Generic.List[string]]::new()
foreach ($g in $objGroups) { foreach ($x in $g) { $objGrouped.Add($x) } }
foreach ($x in $objMapped) { $c = 0; foreach ($y in $objGrouped) { if ($y -eq $x) { $c++ } }; if ($c -ne 1) { $errors.Add("object grouping mismatch for '$x' ($c)") } }
foreach ($x in $objGrouped) { if (-not ($objMapped -contains $x)) { $errors.Add("object grouping: '$x' not in mapping OBJ rows") } }

$written = @{}
# objects
$al = [System.Collections.ArrayList]::new()
$al.AddRange((Header 'all Ukraine faction objects (grouped: buildings, worker, infantry, vehicles, air)'))
for ($gi = 0; $gi -lt $objGroups.Count; $gi++) {
  $al.Add('; ================= ' + $objGroupNames[$gi] + ' =================')
  foreach ($n in $objGroups[$gi]) {
    if (-not $final.ContainsKey($n) -or $finalType[$n] -ne 'OBJ') { $errors.Add("object file: missing generated object '$n'"); continue }
    $al.AddRange($final[$n]); $al.Add('')
  }
}
while ($al.Count -gt 0 -and $al[$al.Count - 1] -eq '') { $al.RemoveAt($al.Count - 1) }
$objOutPath = Join-Path $objDir 'UkraineFaction.ini'
Write-Latin1 $objOutPath $al.ToArray()
$written[$objOutPath] = $al.ToArray()

# command sets (mapping order)
function Write-ListFile([string]$path, [string]$purpose, [string[]]$names, [string[]]$getter) {
  $al2 = [System.Collections.ArrayList]::new()
  $al2.AddRange((Header $purpose))
  foreach ($n in $names) {
    $b = $null
    if ($getter -eq 'final') { $b = $final[$n] } else { $b = $btnFinal[$n] }
    if ($b -eq $null) { $errors.Add("file $(Split-Path $path -Leaf): missing block '$n'"); continue }
    $al2.AddRange($b); $al2.Add('')
  }
  while ($al2.Count -gt 0 -and $al2[$al2.Count - 1] -eq '') { $al2.RemoveAt($al2.Count - 1) }
  Write-Latin1 $path $al2.ToArray()
  $written[$path] = $al2.ToArray()
}
$csNames = @(); $pwrNames = @(); $oclNames = @(); $cbsNames = @()
foreach ($m in $map) {
  if ($m[0] -eq 'CS') { $csNames += $m[2] } elseif ($m[0] -eq 'PWR') { $pwrNames += $m[2] }
  elseif ($m[0] -eq 'OCL') { $oclNames += $m[2] } elseif ($m[0] -eq 'CBS') { $cbsNames += $m[2] }
}
Write-ListFile (Join-Path $outDir 'UkraineCommandSet.ini')       'Ukraine command sets (worker/barracks/palace/armory/blackmarket/stinger/CC/hole-CC/himars/airfield/patriot/shortcut/rank)' $csNames 'final'
$btnNames = @()
foreach ($b in $cloneOrder) { $btnNames += ('Ukr_' + $b) }
Write-ListFile (Join-Path $outDir 'UkraineCommandButton.ini')    'auto-cloned command buttons (Ukr_ clones of base buttons, name-engine updated)' $btnNames 'btn'
Write-ListFile (Join-Path $outDir 'UkraineSpecialPower.ini')     'Ukraine special powers (Himars salvo / Rally / DroneSwarm / Liutyi gunship / ID-check spysat)' $pwrNames 'final'
Write-ListFile (Join-Path $outDir 'UkraineOCL.ini')              'Ukraine object creation lists (Himars salvo, Rally 8/12/16, Drones 4/6/8, ID-check ping)' $oclNames 'final'
Write-ListFile (Join-Path $outDir 'UkraineControlBarScheme.ini') 'Ukraine control bar schemes (base + 3 generals, sides rewritten)' $cbsNames 'final'

# ---------------------------------------------------------------- 8. verification
$defined = @{}
foreach ($k in $index.Keys) {
  $nm = $k.Substring($k.IndexOf('|') + 1)
  if (-not $defined.ContainsKey($nm)) { $defined[$nm] = "base($k)" }
}
$outputBlocks = @{}
function Add-Defined([string]$nm, [string]$where) {
  if ($defined.ContainsKey($nm)) { $errors.Add("duplicate definition of '$nm' ($where vs $($defined[$nm]))"); return }
  $defined[$nm] = $where
}
# defined output names = headers ACTUALLY PRESENT in the written files (not $final/$btnFinal keys):
# an in-memory key can differ from the header the name engine finally wrote (e.g. a block whose
# header was renamed to a derived clone's name), so the files themselves are the source of truth.
$expectedOut = @{}
foreach ($m in $map) { $expectedOut[$m[2]] = $true }
foreach ($b in $cloneOrder) { $expectedOut['Ukr_' + $b] = $true }
foreach ($path in $written.Keys) {
  $wl = $written[$path]
  $leaf = Split-Path $path -Leaf
  $i = 0
  while ($i -lt $wl.Count) {
    $l = $wl[$i]
    $type = $null
    foreach ($t in $TYPES) {
      if ($l -match ('^[ \t]*' + [regex]::Escape($t) + '[ \t]+(\S+)')) {
        $afterType = $l.TrimStart().Substring($t.Length).TrimStart()
        if (-not $afterType.StartsWith('=')) { $type = $t; break }
      }
    }
    if (-not $type) { $i++; continue }
    $name = ($l.TrimStart().Substring($type.Length).Trim() -split '[ \t]+')[0]
    $hIndent = $l.Length - $l.TrimStart().Length
    $endRe = '^[ \t]{0,' + $hIndent + '}(End|END)[ \t]*$'
    $j = $i + 1
    while ($j -lt $wl.Count) { if ($wl[$j] -match $endRe) { break }; $j++ }
    if ($j -ge $wl.Count) { $j = $wl.Count - 1 }
    if (-not $expectedOut.ContainsKey($name)) { $errors.Add("unexpected block '$name' in $leaf (not a mapping NEW or auto-clone button)") }
    Add-Defined $name ("output:" + $leaf)
    $outputBlocks[$name] = @($wl[$i..$j])
    $i = $j + 1
  }
}
$hwDefined = 0
# hand-written (not generated) overlay files whose blocks count as "defined" for verification
$hwFiles = @($hwFile)
$hwSciFile = Join-Path $outDir 'Science\UkraineScience.ini'
if (Test-Path $hwSciFile) { $hwFiles += $hwSciFile }
foreach ($hwf in $hwFiles) {
if (Test-Path $hwf) {
  $hwl = (Read-Latin1 $hwf) -split "`r`n|`n|`r"
  $i = 0
  while ($i -lt $hwl.Count) {
    $l = $hwl[$i]
    $type = $null
    foreach ($t in $TYPES) {
      if ($l -match ('^' + [regex]::Escape($t) + '[ \t]+(\S+)')) { $type = $t; break }
    }
    if (-not $type) { $i++; continue }
    $name = ($l.Substring($type.Length).Trim() -split '[ \t]+')[0]
    $j = $i + 1
    while ($j -lt $hwl.Count) { if ($hwl[$j] -match '^(End|END)[ \t]*$') { break }; $j++ }
    if ($j -ge $hwl.Count) { $j = $hwl.Count - 1 }
    Add-Defined $name 'handwritten'
    $outputBlocks[$name] = @($hwl[$i..$j])
    $hwDefined++
    $i = $j + 1
  }
} else { $errors.Add("handwritten file missing: $hwf") }
}

function Check-Ref([string]$nm, [string]$ctx) {
  # base quirk: some lines end the value with ';' and no space (e.g. 'CommandSet = X;')
  $nm = $nm.TrimEnd(';').Trim()
  if ($nm -eq '') { return }
  if ($defined.ContainsKey($nm)) { return }
  $errors.Add("UNRESOLVED ${ctx}: '$nm' (not defined in base/output/handwritten)")
}
foreach ($n in $outputBlocks.Keys) {
  $b = $outputBlocks[$n]
  $firstTok = $b[0].Trim().Split(' ')[0]
  $inPrereq = $false
  for ($k = 0; $k -lt $b.Count; $k++) {
    $l = $b[$k]
    if ($l -match '^\s*Prerequisites\s*$') { $inPrereq = $true; continue }
    if ($inPrereq) {
      if ($l -match '^\s*End\s*$') { $inPrereq = $false; continue }
      if ($l -match '^\s*Object\s*=\s*(.+)$')   { foreach ($v in ($Matches[1].Trim() -split '\s+')) { Check-Ref $v "$n prereq Object" } }
      if ($l -match '^\s*Science\s*=\s*(.+)$')  { foreach ($v in ($Matches[1].Trim() -split '\s+')) { Check-Ref $v "$n prereq Science" } }
      continue
    }
    switch ($firstTok) {
      'Object'      { }
      'ObjectReskin'{ }
    }
    if ($firstTok -eq 'Object' -or $firstTok -eq 'ObjectReskin') {
      if ($l -match '^\s*CommandSet\s*=\s*(?:=\s*)?(\S+)')    { Check-Ref $Matches[1] "$n CommandSet" }
      if ($l -match '^\s*HoleName\s*=\s*(\S+)')               { Check-Ref $Matches[1] "$n HoleName" }
      if ($l -match '^\s*CreationList\s*=\s*(\S+)')           { Check-Ref $Matches[1] "$n CreationList" }
      if ($l -match '^\s*StartingBuilding\s*=\s*(\S+)')       { Check-Ref $Matches[1] "$n StartingBuilding" }
      if ($l -match '^\s*StartingUnit0\s*=\s*(\S+)')          { Check-Ref $Matches[1] "$n StartingUnit0" }
      if ($l -match '^\s*SpecialPowerTemplate\s*=\s*(\S+)')   { Check-Ref $Matches[1] "$n SpecialPowerTemplate" }
      if ($l -match '^\s*GunshipTemplateName\s*=\s*(\S+)')    { Check-Ref $Matches[1] "$n GunshipTemplateName" }
      if ($l -match '^\s*OCL\s*=\s*(?:INITIAL\s+|FINAL\s+|MIDPOINT\s+)?(\S+)') { Check-Ref $Matches[1] "$n OCL" }
      if ($l -match '^\s*UpgradeOCL\s*=\s*(\S+)\s+(\S+)')     { Check-Ref $Matches[1] "$n UpgradeOCL science"; Check-Ref $Matches[2] "$n UpgradeOCL OCL" }
      if ($l -match '^\s*ReferenceObject\s*=\s*(\S+)')        { Check-Ref $Matches[1] "$n ReferenceObject" }
      if ($l -match '^\s*WorkerObjectName\s*=\s*(\S+)')       { Check-Ref $Matches[1] "$n WorkerObjectName" }
    }
    if ($firstTok -eq 'CommandSet') {
      if ($l -match '^\s*\d+\s*=\s*(\w+)\s*$') { Check-Ref $Matches[1] "$n CS slot button" }
    }
    if ($firstTok -eq 'CommandButton') {
      if ($l -match '^\s*Object\s*=\s*(\S+)')     { if (-not $defined.ContainsKey($Matches[1])) { $reportE.Add("'$n' Object='$($Matches[1])' (not defined in output+base; legacy base object)") } }
      if ($l -match '^\s*SpecialPower\s*=\s*(\S+)') { Check-Ref $Matches[1] "$n SpecialPower" }
      if ($l -match '^\s*Science\s*=\s*(.+)$')    { foreach ($v in ($Matches[1].Trim() -split '\s+')) { if ($v -match '^;') { break }; Check-Ref $v "$n Science" } }
      if ($l -match '^\s*Upgrade\s*=\s*(\S+)')    { Check-Ref $Matches[1] "$n Upgrade" }
    }
    if ($firstTok -eq 'SpecialPower') {
      if ($l -match '^\s*RequiredScience\s*=\s*(\S+)') { Check-Ref $Matches[1] "$n RequiredScience" }
      if ($l -match '^\s*OCL\s*=\s*(\S+)')             { Check-Ref $Matches[1] "$n OCL" }
    }
    if ($firstTok -eq 'ObjectCreationList') {
      if ($l -match '^\s*ObjectNames\s*=\s*(.+)$') { foreach ($v in ($Matches[1].Trim() -split '\s+')) { Check-Ref $v "$n ObjectNames" } }
    }
  }
}
# (5) every mapping NEW defined exactly once
foreach ($m in $map) {
  if (-not $defined.ContainsKey($m[2])) { $errors.Add("mapping NEW not defined: $($m[2])") }
}
# legacy-faction token scan (shared-ok prefixes exempt)
$scanRe = [regex]::new('(GLA|America|China|Lazr|Chem|Slth|Demo|Tank|Nuke|Infa|AirF|SupW|Boss)_[A-Z]\w*')
function Expand-Word([string]$s, [int]$i0, [int]$len) {
  $a = $i0
  while ($a -gt 0 -and [char]::IsLetterOrDigit($s[$a - 1]) -or ($a -gt 0 -and $s[$a - 1] -eq '_')) { $a-- }
  $b = $i0 + $len
  while ($b -lt $s.Length -and ([char]::IsLetterOrDigit($s[$b]) -or $s[$b] -eq '_')) { $b++ }
  return $s.Substring($a, $b - $a)
}
foreach ($path in $written.Keys) {
  $txt = $written[$path] -join "`n"
  foreach ($mm in $scanRe.Matches($txt)) {
    $word = Expand-Word $txt $mm.Index $mm.Length
    if ($defined.ContainsKey($word)) { continue }
    # OCFlag* = GLA flag model/animation asset names (Model = OCFlagGLA_D), shared assets, not object refs
    if ($word -match '^(CINE_|Upgrade_|SCIENCE_|Early_SCIENCE|Nuke_SCIENCE|OCFlag)') { continue }
    $errors.Add("token scan: unresolved legacy token in word '$word' ($path)")
  }
}

# ---------------------------------------------------------------- 9. report
$rep = New-Object System.Collections.Generic.List[string]
$rep.Add('Ukraine faction mod - generation report (architect v2)')
$rep.Add("Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') by tools/ModGen.ps1")
$rep.Add('')
$rep.Add('=== output files (line count / block count) ===')
foreach ($path in $written.Keys) {
  $lines2 = $written[$path]
  $bc = 0
  foreach ($l in $lines2) { if ($l -match '^(Object|ObjectReskin|CommandSet|CommandButton|SpecialPower|Science|PlayerTemplate|ControlBarScheme|ObjectCreationList) \S+') { $bc++ } }
  $rep.Add(('  {0,-46} {1,6} lines, {2,3} blocks' -f (Split-Path $path -Leaf), $lines2.Count, $bc))
}
$rep.Add(('  {0,-46} (hand-written, not generated; {1} blocks counted in verification)' -f 'UkraineHandwrittenButtons.ini + Science\UkraineScience.ini', $hwDefined))
$rep.Add('')
$rep.Add("=== HARD ERRORS: $($errors.Count) ===")
foreach ($e in $errors) { $rep.Add("  [E] $e") }
$rep.Add('')
$rep.Add("=== substitutions / missing sources ===")
if ($notes.Count -eq 0) { $rep.Add('  (none)') }
foreach ($x in $notes) { $rep.Add("  [S] $x") }
$rep.Add('')
$rep.Add("=== derived sources (row OLD = earlier row NEW) ===")
foreach ($x in $derived) { $rep.Add("  [D] $x") }
$rep.Add('')
$rep.Add("=== no-op / redundant tweaks (matched nothing) ===")
if ($noops.Count -eq 0) { $rep.Add('  (none)') }
foreach ($x in $noops) { $rep.Add("  [N] $x") }
$rep.Add('')
$rep.Add("=== auto-cloned buttons ($($cloneOrder.Count)) ===")
$line = ''
foreach ($b in $cloneOrder) { $line += ('Ukr_' + $b + ' ') }
foreach ($chunk in ($cloneOrder | ForEach-Object { 'Ukr_' + $_ })) { }
$rep.Add(('  ' + ($cloneOrder | ForEach-Object { 'Ukr_' + $_ }) -join ', '))
$rep.Add('')
$rep.Add('=== deviations from v2 spec (engine facts discovered in base INIs) ===')
$rep.Add('  [1] Holes: GLAHole* are ObjectReskins of GLAHole with NO Side/Prerequisites/RebuildHoleBehavior lines of their own (inherited).')
$rep.Add('      Spec "LINE Side -> X" on holes was a no-op on reskin text, so each of the 16 hole reskins gets an INSERTed override block')
$rep.Add('      (Side + Prerequisites Object=<own CC> + RebuildHoleBehavior WorkerObjectName=<own worker>) - mirroring base general holes')
$rep.Add('      (Demo_GLAHole pattern). Rebuild target association is therefore carried by the hole Prerequisites, not a rebuild button:')
$rep.Add('      base holes have NO CommandSet at all (rebuild = RebuildHoleBehavior at runtime).')
$rep.Add('  [2] GLAHoleCommandCenterCommandSet (and 3 general rows) have NO base source: no hole CommandSet exists in the base INIs.')
$rep.Add('      4 empty stub CS blocks were generated so the mapping rows resolve; they contain no slots (none to reference).')
$rep.Add('  [3] GLAInfantryRPGTrooper / GLAInfantryAngryMob: no base objects with those names. Closest match = the object the base')
$rep.Add('      barracks button actually builds: GLAInfantryTunnelDefender / GLAInfantryAngryMobNexus. The two auto-cloned buttons')
$rep.Add('      get OVERRIDE tweaks so their Object= points at the new clones.')
$rep.Add('  [4] Per-general worker objects: spec omitted the CS reference. Engine default would keep the SHARED worker CS, so an')
$rep.Add('      OVERRIDE Ukr_GLAWorkerCommandSet -> per-general worker CS was added (both CommandSet lines).')
$rep.Add('  [5] Melnik barracks set: spec said INSERT slot 11, but slot 11 is occupied in that set (Command_UpgradeGLARebelCaptureBuilding);')
$rep.Add('      used free slot 12 instead.')
$rep.Add('  [6] Armory set: spec result order puts HIMARS Battery between slot 9 (ScudLauncher truck) and the slot-10 upgrade; no free')
$rep.Add('      integer exists there. Battery placed in freed slot 11, its line inserted BEFORE the slot-10 upgrade line (line order')
$rep.Add('      matches spec; slot-number-ordered UI would show it after the upgrade).')
$rep.Add('  [7] Ukr_SpecialPowerLiutyi: base donor ALREADY had "RequiredScience = SCIENCE_SpectreGunshipSolo" (spec assumed none).')
$rep.Add('      Replaced that line with SCIENCE_UkrDeepStrike instead of INSERTing a second RequiredScience.')
$rep.Add('  [8] Base scout-drone build button is OBJECT_UPGRADE (Upgrade_AmericaScoutDrone) with NO Object= line; no button in the base')
$rep.Add('      has Object=AmericaVehicleScoutDrone. Hand-written Command_ConstructUkrBober therefore uses a UNIT_BUILD shape with the')
$rep.Add('      source icon SAScout.')
$rep.Add('  [9] QuadCannon cross-type collision: GLAVehicleQuadCannon is both an Object and a base CommandSet (not a mapping CS row).')
$rep.Add('      Name engine renamed the object CommandSet= reference to its own name; a LINE fix restores the base CS reference.')
$rep.Add('  [10] FPV/Bober/SpyDrone: base AmericaVehicleScoutDrone / AmericaVehicleSpyDrone have NO Prerequisites block of their own,')
$rep.Add('      so a Prerequisites block is INSERTed (before BuildCost for FPV/Bober; before VisionRange for SpyDrone, which has no')
$rep.Add('      BuildCost line). Liutyi keeps its base prereq structure but the America object line is deleted and the Ukrainian')
$rep.Add('      CC list + SCIENCE_UkrDeepStrike are inserted.')
$rep.Add('  [11] Base-CC OVERRIDE GLAHoleCommandCenter -> Ukr_GLAHoleCommandCenter is a redundant safeguard: the name-engine identity')
$rep.Add('      default (first mapping row per OLD token) already performs the same rename. Kept for explicitness; expected to show as no-op.')
$rep.Add('  [12] Base rows whose NEW is reused as OLD by derived rows (worker/barracks/armory/CC/shortcut/rank-3 sets): the name engine')
$rep.Add('      must not rename a block''s own identity header - for target T, token T is only ever the block''s own (just header-')
$rep.Add('      rewritten) name, and the "first row per OLD" fallback would otherwise rename it to the FIRST derived clone')
$rep.Add('      (e.g. base worker CS header -> Zel worker set name). The engine now skips tokens equal to the target. The verifier')
$rep.Add('      parses the WRITTEN file headers (not in-memory keys) and flags unexpected/duplicate block names, so header drift is a hard error.')
$rep.Add('  [13] Base quirk: CommandButton Command_PurchaseScienceRebelAmbush2 (and the 2 Chem variants) have a header indented one space')
$rep.Add('      but a column-0 End. The indexer now accepts indented headers and terminates a block at End/END at any indent <= the')
$rep.Add('      header indent (column-0 headers: column-0 End only, unchanged).')
$rep.Add('  [14] Generator implementation note (host toolchain, not a spec deviation): this PowerShell 5.1.26100 build silently collapses')
$rep.Add('      array literals with concatenated elements - @(''literal'' + $x, ...) - into ONE space-joined string. The generator avoids all')
$rep.Add('      such literals (candidate keys and group lists are built via plain concatenation or variable-element arrays).')
$rep.Add('')
$rep.Add('=== observations (not errors) ===')
$rep.Add('  (a) Ukr_Airfield trains BASE America jets (AmericaJetRaptor/Comanche/Aurora/StealthFighter): the auto-cloned airfield build')
$rep.Add('      buttons keep their base Object= because the jets are not OBJ mapping rows. Token scan passes (names defined in base),')
$rep.Add('      but the jets produced are base America objects, not Ukr clones.')
$rep.Add('  (b) Cloned buttons Ukr_Command_AnthraxBombFromShortcut / Ukr_Command_SneakAttackFromShortcut are emitted in the button file')
$rep.Add('      but are no longer referenced by any CS slot after the slot deletions (inert definitions).')
$rep.Add('  (c) ObjectReskin field/Behavior overrides assumed supported (Side, Prerequisites, RebuildHoleBehavior with same ModuleTag_04);')
$rep.Add('      base reskins only override Draw, but the SuperHackers port is permissive.')
$rep.Add('  (d) Ukr_Shtab (base TroopCrawler clone) keeps InitialPayload = ChinaInfantryRedguard 8: it spawns BASE China Redguard')
$rep.Add('      infantry (shared asset; ChinaInfantryRedguard is not an OBJ mapping row, so the name engine leaves it untouched).')
$rep.Add('  (e) Command_ConstructUkrMelnikBarracks reuses the CONTROLBAR:ConstructUkrArmory / CONTROLBAR:ToolTipUkrArmory label keys:')
$rep.Add('      the authoritative CSF key list contains no Ukraine Barracks label key. The button is distinguished by its SUBarracks icon.')
$rep.Add('')
$rep.Add("=== (e) auto-cloned buttons whose Object= is outside output+base ===")
if ($reportE.Count -eq 0) { $rep.Add('  (none)') }
foreach ($x in $reportE) { $rep.Add("  $x") }
$rep.Add('')
$rep.Add('=== final DisplayName keys used (all present in CSF key list) ===')
$rep.Add('  OBJECT:UkrCommandCenter, OBJECT:UkrPatriot, OBJECT:UkrHimars, OBJECT:UkrHimarsMobile, OBJECT:UkrShtab, OBJECT:UkrSokol,')
$rep.Add('  OBJECT:UkrVesna, OBJECT:UkrVolunteer, OBJECT:UkrFPV, OBJECT:UkrBober, OBJECT:UkrReconDrone, OBJECT:UkrLiutyi,')
$rep.Add('  OBJECT:UkrMiG, OBJECT:UkrAbrams, OBJECT:UkrAirfield')
$rep.Add('  CONTROLBAR:ConstructUkrShtab, CONTROLBAR:ToolTipUkrShtab, CONTROLBAR:ConstructUkrVolunteer, CONTROLBAR:ToolTipUkrVolunteer,')
$rep.Add('  CONTROLBAR:ConstructUkrSokol, CONTROLBAR:ToolTipUkrSokol, CONTROLBAR:ConstructUkrVesna, CONTROLBAR:ToolTipUkrVesna,')
$rep.Add('  CONTROLBAR:ConstructUkrBober, CONTROLBAR:ToolTipUkrBober, CONTROLBAR:ConstructUkrArmory, CONTROLBAR:ToolTipUkrArmory,')
$rep.Add('  CONTROLBAR:UkrDroneSwarm, CONTROLBAR:ToolTipUkrDroneSwarm, CONTROLBAR:UkrLiutyiLaunch, CONTROLBAR:ToolTipUkrLiutyiLaunch,')
$rep.Add('  CONTROLBAR:UkrIDCheck, CONTROLBAR:ToolTipUkrIDCheck, CONTROLBAR:ToolTipUkrDeepStrike')
$rep.Add('  SCIENCE:UkrDeepStrike')
$rep.Add('')
$rep.Add('=== donor substitutions (hand-written buttons) ===')
$rep.Add('  Command_ConstructUkrShtab                    <- Command_ConstructAmericaAirfield   (ButtonImage SAACommand)')
$rep.Add('  Command_ConstructUkrVolunteer                <- Command_ConstructGLAInfantryRebel  (ButtonImage SURebel)')
$rep.Add('  Command_ConstructUkrSokol                    <- Command_ConstructGLAInfantryJarmenKell (ButtonImage SUJermanKell1)')
$rep.Add('  Command_UkrDroneSwarm + FromShortcut         <- Command_Ambush + FromShortcut      (SSGLAAmbush, SpecialPower=Ukr_SuperweaponDroneSwarm,')
$rep.Add('                                                          Science SCIENCE_RebelAmbush1/2/3)')
$rep.Add('  Command_PurchaseScienceUkrDeepStrike         <- Command_PurchaseScienceRebelAmbush1 (labels added, SSGLAAmbush)')
$rep.Add('  Command_ConstructUkrZelArmory + UkrHromArmory <- Command_ConstructGLAArmsDealer     (SUArmsDealer)')
$rep.Add('  Command_ConstructUkrMelnikBarracks           <- Command_ConstructGLABarracks         (SUBarracks)')
$rep.Add('  Command_ConstructUkrBober                    <- UNIT_BUILD shape (no base button has Object=AmericaVehicleScoutDrone; icon SAScout)')
$rep.Add('')
$rep.Add('=== engine-collision / other notable LINE fixes ===')
$rep.Add('  (d) Ukr_GAVehicleQuadCannon CommandSet= restored to base GLAVehicleQuadCannon (object/CS name collision; see deviation [9]).')
$rep.Add('  (f) Worker set slot 8 (ScudStorm silo) deleted, slot 11 = airfield button (Melnyk: airfield line deleted, slot 12 = barracks).')
$rep.Add('  (g) Hrom CC MT_11 OCLSpecialPower: Rally OCLs -> Drone OCLs (ObjectNames=Ukr_FPVDrone, Count 4/6/8 via OCL tweaks).')
$rep.Add('  (h) Melnyk CC MT_41 OCLSpecialPower (ID check ping) inserted; Liutyi gunship deployment MT_40 inserted on all three general CCs.')
$rep.Add('')

Write-Latin1 $reportFile $rep.ToArray()

# ---------------------------------------------------------------- 10. console summary
Write-Host ''
Write-Host ('===== ModGen summary =====')
Write-Host ('mapping rows: ' + $map.Count + ' | auto-clone buttons: ' + $cloneOrder.Count)
Write-Host ('handwritten blocks counted: ' + $hwDefined)
foreach ($path in $written.Keys) {
  $ls = $written[$path]
  $bc = 0
  foreach ($l in $ls) { if ($l -match '^(Object|ObjectReskin|CommandSet|CommandButton|SpecialPower|Science|PlayerTemplate|ControlBarScheme|ObjectCreationList) \S+') { $bc++ } }
  Write-Host ('  ' + (Split-Path $path -Leaf) + ' : ' + $ls.Count + ' lines, ' + $bc + ' blocks')
}
Write-Host ('HARD ERRORS: ' + $errors.Count)
foreach ($e in $errors) { Write-Host '  [E] ' + $e }
Write-Host ('no-op tweaks: ' + $noops.Count)
Write-Host ('report: ' + $reportFile)
if ($errors.Count -eq 0) { Write-Host 'RESULT: OK' } else { Write-Host 'RESULT: FAIL' }
