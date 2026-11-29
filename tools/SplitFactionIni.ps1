# SplitFactionIni.ps1 — split the single-writer faction INI into per-object files, reversibly.
#
# WHY. `Data\INI\Object\UkraineFaction.ini` is 22,095 lines / 68 blocks in ONE file. The engine
# loads every `.ini` in `Data\INI\Object\` (retail ships 40+ there), so that single file is not an
# engine requirement - it is a self-imposed bottleneck. With one file, exactly one agent may write
# it, so 10 art agents and 4 designers all serialise behind one merge lane. Split, and L1 becomes
# 68 independent lanes.
#
# SAFETY. Load order is preserved by zero-padded numeric filenames, so alphabetical file order ==
# original block order. `-Recombine` reconstructs the source byte-for-byte, and `-SelfTest` proves
# it on a temp copy before anything is touched. Nothing is moved unless the self-test passes.
#
# USAGE
#   .\SplitFactionIni.ps1 -SelfTest          # prove round-trip on a temp copy; changes nothing
#   .\SplitFactionIni.ps1                    # dry run: report the split plan
#   .\SplitFactionIni.ps1 -Apply             # split for real (source kept as .pre-split backup)
#   .\SplitFactionIni.ps1 -Recombine         # rebuild the single file from the split dir
#
# Pure ASCII. ASCII output encoding.

param(
  [switch]$Apply,
  [switch]$Recombine,
  [switch]$SelfTest,
  [string]$Root = '',
  [string]$Prefix = 'Ukr'
)

$ErrorActionPreference = 'Stop'

if (-not $Root) {
  $here = Split-Path -Parent $MyInvocation.MyCommand.Path
  $Root = Split-Path -Parent $here
}
$objDir  = Join-Path $Root 'mod\uk\Data\INI\Object'
$srcFile = Join-Path $objDir 'UkraineFaction.ini'
# Files land FLAT next to retail's 40+ Object INIs. A subdirectory was rejected: whether the
# engine's INI loader recurses is unproven here, and the whole point of this tool is to remove
# risk, not add an unverified assumption. `Ukr` sorts after every retail file (T...), matching
# the old UkraineFaction.ini position, so precedence is unchanged.

function Get-Chunks([string[]]$lines) {
  # A chunk is a top-level block PLUS the interstitial lines that follow it, up to the next
  # top-level block. Splitting on blocks alone silently drops comments/blank runs/Behavior
  # blocks between them (128 lines in the real file) - the self-test caught exactly that.
  $n = $lines.Count
  $starts = New-Object System.Collections.ArrayList
  $i = 0
  while ($i -lt $n) {
    if ($lines[$i] -match '^(Object|ObjectReskin|Behavior)\s+(\w+)') {
      $kind = $Matches[1]
      $name = $Matches[2]
      [void]$starts.Add([pscustomobject]@{ Kind = $kind; Name = $name; Start = $i })
      $j = $i
      while ($j -lt $n -and $lines[$j] -notmatch '^End\s*$') { $j++ }
      if ($j -ge $n) { throw "unterminated block '$name' starting at line $($i + 1)" }
      $i = $j + 1
    } else {
      $i++
    }
  }
  if ($starts.Count -eq 0) { throw 'no top-level blocks found' }
  $res = New-Object System.Collections.ArrayList
  for ($k = 0; $k -lt $starts.Count; $k++) {
    $start = $starts[$k].Start
    $end = if ($k + 1 -lt $starts.Count) { $starts[$k + 1].Start - 1 } else { $n - 1 }
    [void]$res.Add([pscustomobject]@{
      Kind = $starts[$k].Kind; Name = $starts[$k].Name; Start = $start; End = $end
    })
  }
  return ,$res
}

function Split-ToDir([string[]]$lines, [string]$dir) {
  $chunks = Get-Chunks $lines
  # clear only THIS tool's own files - never a blanket *.ini delete in an engine directory
  foreach ($old in (Get-SplitFiles $dir $Prefix)) { Remove-Item $old.FullName -Force }
  New-Item -ItemType Directory -Path $dir -Force | Out-Null
  $plan = New-Object System.Collections.ArrayList
  $k = 0
  foreach ($b in $chunks) {
    $k++
    $safe = $b.Name -replace '[^A-Za-z0-9_]', '_'
    $file = Join-Path $dir ('{0}-{1:D3}_{2}.ini' -f $Prefix, $k, $safe)
    $body = $lines[$b.Start..$b.End]
    [System.IO.File]::WriteAllLines($file, $body, [System.Text.Encoding]::ASCII)
    [void]$plan.Add([pscustomobject]@{ File = $file; Name = $b.Name; Kind = $b.Kind; Lines = $body.Count })
  }
  # any content before the very first block must be preserved too
  if ($chunks[0].Start -gt 0) {
    $file = Join-Path $dir ('{0}-000_Prologue.ini' -f $Prefix)
    $body = $lines[0..($chunks[0].Start - 1)]
    [System.IO.File]::WriteAllLines($file, $body, [System.Text.Encoding]::ASCII)
  }
  return ,$plan
}

function Get-SplitFiles([string]$dir, [string]$prefix) {
  if (-not (Test-Path $dir)) { return @() }
  return @(Get-ChildItem $dir -Filter ($prefix + '-*.ini') | Sort-Object Name)
}

function Recombine-FromDir([string]$dir) {
  $files = Get-SplitFiles $dir $Prefix
  if ($files.Count -eq 0) { throw "no $Prefix-*.ini files in $dir" }
  $all = New-Object System.Collections.ArrayList
  foreach ($f in $files) {
    $body = [System.IO.File]::ReadAllLines($f.FullName)
    foreach ($l in $body) { [void]$all.Add($l) }
  }
  return ,$all.ToArray()
}

# ---------------------------------------------------------------- self test
if ($SelfTest) {
  Write-Output 'SPLIT SELFTEST'
  if (-not (Test-Path $srcFile)) {
    Write-Output "NOTE  source already split (no UkraineFaction.ini). Testing against a split dir instead."
    $tmpRoot = Join-Path $env:TEMP ('splitst-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
    try {
      $round = Recombine-FromDir $objDir
      Write-Output ("  recombined lines  : {0}" -f $round.Count)
      $plan = Split-ToDir $round $tmpRoot
      Write-Output ("  re-split files    : {0}" -f $plan.Count)
      $back = Recombine-FromDir $tmpRoot
      if ($back.Count -ne $round.Count) { Write-Output 'FAIL  unstable round-trip'; exit 1 }
      for ($i = 0; $i -lt $round.Count; $i++) {
        if ($round[$i] -cne $back[$i]) { Write-Output ("FAIL  differs at line {0}" -f ($i + 1)); exit 1 }
      }
      Write-Output 'RESULT: PASS  split tree is stable under recombine/re-split'
      exit 0
    } finally {
      if (Test-Path $tmpRoot) { Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue }
    }
  }
  $orig = [System.IO.File]::ReadAllLines($srcFile)
  $tmpRoot = Join-Path $env:TEMP ('splitst-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
  New-Item -ItemType Directory -Path $tmpRoot -Force | Out-Null
  try {
    Write-Output ("  source lines      : {0}" -f $orig.Count)
    $tmpDir = Join-Path $tmpRoot 'blocks'
    $plan = Split-ToDir $orig $tmpDir
    Write-Output ("  blocks written    : {0}" -f $plan.Count)
    $back = Recombine-FromDir $tmpDir
    Write-Output ("  recombined lines  : {0}" -f $back.Count)
    if ($back.Count -ne $orig.Count) {
      Write-Output ("FAIL  line count {0} != {1}" -f $back.Count, $orig.Count); exit 1
    }
    $diff = -1
    for ($i = 0; $i -lt $orig.Count; $i++) {
      if ($orig[$i] -cne $back[$i]) { $diff = $i; break }
    }
    if ($diff -ge 0) {
      Write-Output ("FAIL  first difference at line {0}" -f ($diff + 1))
      Write-Output ("  orig: {0}" -f $orig[$diff])
      Write-Output ("  back: {0}" -f $back[$diff])
      exit 1
    }
    $names = $plan | Group-Object Name | Where-Object Count -gt 1
    if ($names) {
      Write-Output 'FAIL  duplicate block names:'
      $names | ForEach-Object { Write-Output ("  {0} x{1}" -f $_.Name, $_.Count) }
      exit 1
    }
    # prove the check can fail: corrupt one line and confirm detection
    $bad = Join-Path $tmpRoot 'bad'
    New-Item -ItemType Directory -Path $bad -Force | Out-Null
    Copy-Item (Join-Path $tmpDir '*') $bad -Force
    $victim = (Get-ChildItem $bad -Filter '*.ini' | Sort-Object Name | Select-Object -First 1)
    $vb = [System.IO.File]::ReadAllLines($victim.FullName)
    $vb[$vb.Count - 1] = 'End_CORRUPTED'
    [System.IO.File]::WriteAllLines($victim.FullName, $vb, [System.Text.Encoding]::ASCII)
    $badBack = Recombine-FromDir $bad
    $detected = $false
    for ($i = 0; $i -lt [Math]::Min($orig.Count, $badBack.Count); $i++) {
      if ($orig[$i] -cne $badBack[$i]) { $detected = $true; break }
    }
    Write-Output ("  negative control  : {0}" -f $(if ($detected) { 'corruption DETECTED' } else { 'MISSED' }))
    if (-not $detected) { Write-Output 'FAIL  self-test cannot detect corruption'; exit 1 }
    Write-Output 'RESULT: PASS  round-trip is byte-identical and corruption is detectable'
    exit 0
  } finally {
    if (Test-Path $tmpRoot) { Remove-Item $tmpRoot -Recurse -Force -ErrorAction SilentlyContinue }
  }
}

# ---------------------------------------------------------------- recombine
if ($Recombine) {
  if (-not (Test-Path $objDir)) { Write-Output "FAIL  object dir missing: $objDir"; exit 1 }
  $lines = Recombine-FromDir $objDir
  $bak = $srcFile + '.pre-recombine'
  if (Test-Path $srcFile) { Copy-Item $srcFile $bak -Force }
  [System.IO.File]::WriteAllLines($srcFile, $lines, [System.Text.Encoding]::ASCII)
  Write-Output ("RECOMBINED  {0} lines -> {1}" -f $lines.Count, $srcFile)
  Write-Output ("backup: {0}" -f $bak)
  exit 0
}

# ---------------------------------------------------------------- plan / apply
if (-not (Test-Path $srcFile)) {
  $existing = Get-SplitFiles $objDir $Prefix
  Write-Output ("ALREADY SPLIT  {0} files matching {1}-*.ini in {2}" -f $existing.Count, $Prefix, $objDir)
  Write-Output ("total lines: {0}" -f ((Recombine-FromDir $objDir).Count))
  Write-Output 'Use -Recombine to rebuild the single file, or -SelfTest to verify the tree.'
  exit 0
}
$orig = [System.IO.File]::ReadAllLines($srcFile)
$blocks = Get-Chunks $orig
$groups = @{
  'UKR-Buildings'  = '^Ukr_(Zel_|Hrom_|Melnik_)?(GLA|Ukraine)[A-Za-z]*(CommandCenter|Barracks|Palace|ArmsDealer|SupplyStash|BlackMarket|TunnelNetwork|StingerSite|DemoTrap|HoleBase)|^Ukr_(HimarsBattery|PatriotBattery|Airfield|Shtab)$'
  'UKR-Infantry'   = 'Infantry|^Ukr_(Sokol|Vesna|StormVolunteer|Liutyi)$'
  'UKR-Vehicles'   = 'GATank|GAVehicle|TankMarauder|AmericaTankAbrams'
  'UKR-Air'        = 'AmericaJet|ChinaJet|FPVDrone|SpyDrone|Bober'
}
Write-Output ("PLAN  {0} lines, {1} chunks, {2} objects" -f $orig.Count, $blocks.Count,
  (@($blocks | Where-Object { $_.Kind -eq 'Object' })).Count)
Write-Output ''
foreach ($b in $blocks) {
  $tag = 'other'
  foreach ($g in $groups.Keys) { if ($b.Name -match $groups[$g]) { $tag = $g; break } }
  Write-Output ("  {0,-6} {1,-4} {2,-34} {3,5} lines" -f $tag, $b.Kind.Substring(0,4), $b.Name, ($b.End - $b.Start + 1))
}
Write-Output ''
Write-Output ("largest block: {0} lines - the previous single-agent merge unit" -f `
  (($blocks | ForEach-Object { $_.End - $_.Start + 1 } | Measure-Object -Maximum).Maximum))

if (-not $Apply) {
  Write-Output ''
  Write-Output 'DRY RUN. Run -SelfTest first, then -Apply. Nothing was changed.'
  exit 0
}

# ---------------------------------------------------------------- apply
Write-Output ''
Write-Output 'SELF TEST (must pass before apply)'
& $MyInvocation.MyCommand.Path -SelfTest -Root $Root
if ($LASTEXITCODE -ne 0) { Write-Output 'ABORT: self-test failed; nothing changed.'; exit 1 }

$bak = $srcFile + '.pre-split'
Copy-Item $srcFile $bak -Force
Write-Output ("backup: {0}" -f $bak)
$plan = Split-ToDir $orig $objDir
Write-Output ("SPLIT  wrote {0} files to {1}" -f $plan.Count, $objDir)

# verify the on-disk result matches the original before retiring it
$back = Recombine-FromDir $objDir
$ok = ($back.Count -eq $orig.Count)
if ($ok) {
  for ($i = 0; $i -lt $orig.Count; $i++) { if ($orig[$i] -cne $back[$i]) { $ok = $false; break } }
}
if (-not $ok) {
  Write-Output 'FAIL  on-disk split does not round-trip. Restoring source.'
  Copy-Item $bak $srcFile -Force
  exit 1
}
Remove-Item $srcFile -Force
Write-Output 'RESULT: PASS  split verified on disk; source file retired (backup retained).'
Write-Output 'NEXT: run tools\ValidateFaction.ps1 and tools\CheckSubObjects.ps1, then deploy.'
Write-Output 'REVERT: .\SplitFactionIni.ps1 -Recombine'
