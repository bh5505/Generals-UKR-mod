# EmitObjectSubset.ps1 - write a UkraineFaction.ini containing ONLY a chosen set of Object blocks.
#
# WHY THIS EXISTS
#   The mod dies at startup with `Uncaught Exception during initialization` - a BARE error code, so no
#   file and no line are printed (GameEngine.cpp:736-739 swallows everything into that one string).
#   File-level bisect is pointless because Data\INI\Object\UkraineFaction.ini is 49+ blocks that
#   cross-reference each other. Block-level bisect has never been done. This tool makes block-level
#   bisect cheap: it emits a tree whose object file holds a chosen subset, so a boot test isolates
#   those blocks and nothing else.
#
# WHY RESKIN PARENTS ARE AUTO-ADDED
#   `ObjectReskin <child> <parent>` is the ONE intra-file reference that is fatal at init:
#       ThingFactory::parseObjectDefinition() -> findTemplate(parent) == null
#         -> DEBUG_CRASH + throw INI_INVALID_DATA      (ThingFactory.cpp:420-424)
#   So resolving the parent is not optional and this tool always closes over it. Pulling the parent in
#   automatically is NOT hiding a defect: it removes a defect the subset itself would have created.
#
# WHAT IS *NOT* AUTO-CLOSED (reported instead)
#   Prerequisites { Object = ... }  -> ProductionPrerequisite::resolveNames only DEBUG_ASSERTCRASHes
#                                      (ProductionPrerequisite.cpp:86-91); the pointer is left null and
#                                      init continues. Non-fatal, so we report and leave it - see
#                                      -ClosePrereqs to pull them in anyway for a cleaner match test.
#   BuildVariations = ...           -> compared by NAME only (ThingTemplate.cpp:1538-1549). Non-fatal.
#   Anything in Data\INI\CommandSet, Science, SpecialPower, OCL, ... that names an excluded object is
#   a CROSS-FILE dangle. Reported separately; it is an artefact of the subset, not of the shipped mod.
#
# REFERENCE GATE
#   After emitting, this runs tools\CheckReferences.ps1 twice: once on the FULL tree (baseline) and
#   once on the subset. It prints the DIFF - references that the subset newly breaks - split by whether
#   the referring line lives in a block we kept (a real defect in the artefact) or a block we dropped
#   (expected). Nothing is suppressed.
#
# Usage:
#   EmitObjectSubset.ps1 -Objects Ukr_GLACommandCenter,Ukr_GLAInfantryWorker -OutDir D:\t\T2
#   EmitObjectSubset.ps1 -Objects @('Ukr_HimarsBattery') -OutDir D:\t\T7 -OverlayOnly
#   EmitObjectSubset.ps1 -Objects Ukr_GLACommandCenter -OutDir D:\t\T1 -ClosePrereqs
param(
  # Names as they appear after `Object ` / `ObjectReskin ` in UkraineFaction.ini.
  [Parameter(Mandatory=$true)][string[]]$Objects,
  # Destination tree (full copy of mod\uk) or, with -OverlayOnly, destination for the INI subtree.
  [Parameter(Mandatory=$true)][string]$OutDir,
  [string]$Source = 'C:\Users\libby\Default Project\mod\uk',
  [string]$BaseDir = 'C:\Users\libby\Default Project\mod\work\inizzh\Data\INI',
  # Also pull in blocks named by Prerequisites{Object=} and BuildVariations. Off by default: those
  # references are non-fatal, and for a boot bisect we want the MINIMAL set, not a fat closure.
  [switch]$ClosePrereqs,
  # Emit only Data\INI\Object\UkraineFaction.ini under OutDir instead of copying the whole tree.
  # This is what the archive builder wants: BigPack -BaseBig then replaces exactly one file.
  [switch]$OverlayOnly,
  # Skip the two CheckReferences runs (only for speed while iterating by hand).
  [switch]$SkipReferenceCheck,
  [string]$ReportPath
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$relObj = 'Data\INI\Object\UkraineFaction.ini'
$srcIni = Join-Path $Source $relObj
if (-not (Test-Path $srcIni)) { throw "object file not found: $srcIni" }
$OutDir = [System.IO.Path]::GetFullPath($OutDir)

# ---------------------------------------------------------------- parse the file into blocks
$lines = [System.IO.File]::ReadAllLines($srcIni)
$openers = New-Object System.Collections.ArrayList
for ($i = 0; $i -lt $lines.Count; $i++) {
  if ($lines[$i] -match '^(Object|ObjectReskin)\s+(\S+)\s*(.*)$') {
    $kind = $matches[1]
    $nm = $matches[2]
    $parent = $null
    # For ObjectReskin the third token is the parent to copy from.
    if ($kind -eq 'ObjectReskin') { $parent = ($matches[3] -split '\s+')[0] }
    [void]$openers.Add([pscustomobject]@{
      Index  = $openers.Count
      Kind   = $kind
      Name   = $nm
      Parent = $parent
      Start  = $i
    })
  }
}
if ($openers.Count -eq 0) { throw "no Object/ObjectReskin blocks found in $srcIni" }
for ($b = 0; $b -lt $openers.Count; $b++) {
  if ($b + 1 -lt $openers.Count) { $endIdx = $openers[$b + 1].Start - 1 } else { $endIdx = $lines.Count - 1 }
  $openers[$b] | Add-Member -NotePropertyName End -NotePropertyValue $endIdx -Force
}
$preamble = if ($openers[0].Start -gt 0) { $lines[0..($openers[0].Start - 1)] } else { @() }

$byName = @{}
foreach ($o in $openers) { $byName[$o.Name] = $o }
$fileNames = @($openers | ForEach-Object { $_.Name })

# Fields worth reporting even though they are not fatal. Collected per block for the manifest.
function Get-BlockRefs([object]$blk) {
  $body = $lines[$blk.Start..$blk.End]
  $refs = [pscustomobject]@{
    PrereqObject   = @()
    BuildVariation = @()
    Model          = @()
  }
  $inPrereq = $false
  foreach ($l in $body) {
    $s = $l -replace '\s*;.*$', ''
    if ($s -match '^\s*Prerequisites\s*$')   { $inPrereq = $true; continue }
    if ($inPrereq -and $s -match '^\s*End\s*$') { $inPrereq = $false; continue }
    if ($inPrereq -and $s -match '^\s*Object\s*=\s*(.+)$') { $refs.PrereqObject += ($matches[1] -split '\s+' | Where-Object { $_ }) }
    if ($s -match '^\s*BuildVariations\s*=\s*(.+)$')       { $refs.BuildVariation += ($matches[1] -split '\s+' | Where-Object { $_ }) }
    if ($s -match '^\s*Model\s*=\s*(\S+)')                 { $refs.Model += $matches[1] }
  }
  return $refs
}

# ---------------------------------------------------------------- resolve the requested set
$wanted = New-Object System.Collections.Generic.List[string]
$unknown = New-Object System.Collections.Generic.List[string]
foreach ($n in ($Objects | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
  if ($byName.ContainsKey($n)) { if (-not $wanted.Contains($n)) { $wanted.Add($n) } }
  else { $unknown.Add($n) }
}
if ($wanted.Count -eq 0) { throw "none of the requested objects exist in $srcIni" }

# Fatal-class closure: ObjectReskin parent. Always on, always recursive.
$addedFatal = New-Object System.Collections.Generic.List[string]
$queue = New-Object System.Collections.Generic.Queue[string]
foreach ($n in $wanted) { $queue.Enqueue($n) }
$seen = New-Object System.Collections.Generic.HashSet[string]
foreach ($n in $wanted) { [void]$seen.Add($n) }
while ($queue.Count -gt 0) {
  $cur = $queue.Dequeue()
  $blk = $byName[$cur]
  if ($blk.Parent -and $blk.Parent -ne 'None') {
    if (-not $byName.ContainsKey($blk.Parent)) {
      throw ("{0} is an ObjectReskin of '{1}', which is not defined in this file. The subset cannot " +
             "satisfy it - that is a genuine dangle in the SOURCE, not something this tool can fix.") -f $cur, $blk.Parent
    }
    if ($seen.Add($blk.Parent)) {
      $wanted.Add($blk.Parent)
      $addedFatal.Add("$($blk.Parent)  (parent of $cur)")
      $queue.Enqueue($blk.Parent)
    }
  }
}

# Optional advisory closure.
$addedSoft = New-Object System.Collections.Generic.List[string]
if ($ClosePrereqs) {
  $queue2 = New-Object System.Collections.Generic.Queue[string]
  foreach ($n in $wanted) { $queue2.Enqueue($n) }
  while ($queue2.Count -gt 0) {
    $cur = $queue2.Dequeue()
    $r = Get-BlockRefs $byName[$cur]
    foreach ($t in @($r.PrereqObject) + @($r.BuildVariation)) {
      if ($byName.ContainsKey($t) -and $seen.Add($t)) {
        $wanted.Add($t); $addedSoft.Add("$t  (referenced by $cur)"); $queue2.Enqueue($t)
      }
    }
  }
}

# ---------------------------------------------------------------- emit
$keep = @($openers | Where-Object { $seen.Contains($_.Name) } | Sort-Object Index)
$out = New-Object System.Collections.Generic.List[string]
foreach ($l in $preamble) { $out.Add($l) }
foreach ($b in $keep) {
  $out.Add("; ---- subset block: $($b.Name) (was lines $($b.Start + 1)-$($b.End + 1)) ----")
  for ($i = $b.Start; $i -le $b.End; $i++) { $out.Add($lines[$i]) }
  $out.Add('')
}

$dstIni = Join-Path $OutDir $relObj
$dstDir = Split-Path $dstIni -Parent
if (-not (Test-Path $dstDir)) { New-Item -ItemType Directory -Path $dstDir -Force | Out-Null }
[System.IO.File]::WriteAllText($dstIni, ($out -join "`r`n") + "`r`n", [System.Text.Encoding]::ASCII)

if (-not $OverlayOnly) {
  # Full tree: copy everything, then the object file we just wrote wins.
  $tmpCopy = Join-Path ([System.IO.Path]::GetTempPath()) ("objsetsub-" + [guid]::NewGuid().ToString('N') + '.ini')
  Copy-Item $dstIni $tmpCopy -Force
  if (-not (Test-Path $OutDir)) { New-Item -ItemType Directory -Path $OutDir -Force | Out-Null }
  robocopy $Source $OutDir /E /NFL /NDL /NJH /NJS /NP | Out-Null
  Copy-Item $tmpCopy $dstIni -Force
  Remove-Item $tmpCopy -Force -ErrorAction SilentlyContinue
}

# ---------------------------------------------------------------- reference gate: baseline vs subset
# IMPORTANT: CheckReferences resolves names against the WHOLE overlay, not just the object file. If we
# pointed it at the overlay-only output it would think every Ukraine Science/SpecialPower/Upgrade had
# vanished and report a pile of dangles that have nothing to do with the subset. So both runs use a
# complete copy of Data\INI; only the object file differs between them.
$introduced = @()
$verdict = 'SKIPPED'
if (-not $SkipReferenceCheck) {
  function Invoke-CheckRefs([string]$ourDir) {
    $o = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckReferences.ps1') -OurDir $ourDir -BaseDir $BaseDir 2>&1
    $fails = @($o | Where-Object { $_ -match '^\s+\S+\.ini:\d+' } | ForEach-Object { $_.Trim() })
    return [pscustomobject]@{ Fails = $fails; Result = (($o | Select-String 'RESULT:').Line) }
  }
  $checkRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("objsubref-" + [guid]::NewGuid().ToString('N'))
  $checkIni = Join-Path $checkRoot 'Data\INI'
  New-Item -ItemType Directory -Path $checkRoot -Force | Out-Null
  robocopy (Join-Path $Source 'Data\INI') $checkIni /E /NFL /NDL /NJH /NJS /NP | Out-Null
  Copy-Item $dstIni (Join-Path $checkIni 'Object\UkraineFaction.ini') -Force
  try {
    $baseSet = New-Object System.Collections.Generic.HashSet[string]
    $baseRun = Invoke-CheckRefs (Join-Path $Source 'Data\INI')
    foreach ($f in $baseRun.Fails) { [void]$baseSet.Add($f) }
    $subRun = Invoke-CheckRefs $checkIni
    foreach ($f in $subRun.Fails) { if (-not $baseSet.Contains($f)) { $introduced += $f } }
  } finally {
    Remove-Item $checkRoot -Recurse -Force -ErrorAction SilentlyContinue
  }

  # Classify each introduced dangle. `Object = ` prereq lines are the usual cause, and the target name
  # is the third token. If the target is a block we KEPT, the artefact is genuinely broken; if it is a
  # block we DROPPED, the dangle is an expected property of a subset and must not be hidden.
  $keptNames = @($keep | ForEach-Object { $_.Name })
  $classified = foreach ($d in $introduced) {
    $target = $null
    if ($d -match '->\s*(\S+)') { $target = $matches[1] }
    $kind = 'UNCLASSIFIED'
    if ($target) {
      if ($keptNames -contains $target) { $kind = 'TARGET-KEPT' } else { $kind = 'TARGET-DROPPED' }
    }
    [pscustomobject]@{ Ref = $d; Target = $target; Kind = $kind }
  }
  $introduced = @($classified)
  if (@($introduced | Where-Object { $_.Kind -eq 'TARGET-KEPT' }).Count -gt 0) { $verdict = 'FAIL' }
  elseif ($introduced.Count -gt 0) { $verdict = 'PASS (expected subset dangles)' }
  else { $verdict = 'PASS' }
} else {
  $introduced = @()
}

# ---------------------------------------------------------------- report
$sb = New-Object System.Text.StringBuilder
[void]$sb.AppendLine("# EmitObjectSubset report")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("source      : $srcIni")
[void]$sb.AppendLine("out         : $dstIni")
$modeTxt = 'full tree'
if ($OverlayOnly) { $modeTxt = 'overlay-only' }
[void]$sb.AppendLine("mode        : $modeTxt")
[void]$sb.AppendLine("kept blocks : $($keep.Count) of $($openers.Count)")
[void]$sb.AppendLine("requested   : $($wanted.Count - $addedFatal.Count - $addedSoft.Count) named by caller")
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## Blocks emitted (file order)")
foreach ($b in $keep) { [void]$sb.AppendLine(("  {0,-12} {1}" -f $b.Kind, $b.Name)) }
[void]$sb.AppendLine("")
if ($addedFatal.Count -gt 0) {
  [void]$sb.AppendLine("## Auto-added: ObjectReskin parents (FATAL if missing - ThingFactory.cpp:420-424)")
  foreach ($a in $addedFatal) { [void]$sb.AppendLine("  + $a") }
  [void]$sb.AppendLine("")
} else {
  [void]$sb.AppendLine("## Auto-added: ObjectReskin parents")
  [void]$sb.AppendLine("  (none - every reskin in the set already had its parent)")
  [void]$sb.AppendLine("")
}
if ($ClosePrereqs) {
  [void]$sb.AppendLine("## Auto-added: prerequisites / build variations (-ClosePrereqs)")
  if ($addedSoft.Count -eq 0) { [void]$sb.AppendLine("  (none)") } else { foreach ($a in $addedSoft) { [void]$sb.AppendLine("  + $a") } }
  [void]$sb.AppendLine("")
}
if ($unknown.Count -gt 0) {
  [void]$sb.AppendLine("## Requested names that do not exist in the file")
  foreach ($u in $unknown) { [void]$sb.AppendLine("  ? $u") }
  [void]$sb.AppendLine("")
}

# Per-block references, so the reader can see what each archive still leans on.
[void]$sb.AppendLine("## References held by the emitted blocks")
foreach ($b in $keep) {
  $r = Get-BlockRefs $b
  $inFilePrereq = @($r.PrereqObject | Where-Object { $byName.ContainsKey($_) -and -not $seen.Contains($_) })
  $missingPrereq = @($r.PrereqObject | Where-Object { -not $byName.ContainsKey($_) })
  $bvMissing = @($r.BuildVariation | Where-Object { -not $seen.Contains($_) })
  if ($inFilePrereq.Count -or $missingPrereq.Count -or $bvMissing.Count) {
    [void]$sb.AppendLine("  $($b.Name)")
    if ($inFilePrereq.Count) { [void]$sb.AppendLine("    prereq -> dropped sibling : $($inFilePrereq -join ' ')   (non-fatal at init)") }
    if ($missingPrereq.Count) { [void]$sb.AppendLine("    prereq -> not in this file: $($missingPrereq -join ' ')   (non-fatal at init)") }
    if ($bvMissing.Count)     { [void]$sb.AppendLine("    BuildVariations -> absent : $($bvMissing -join ' ')   (non-fatal)") }
  }
}
[void]$sb.AppendLine("")
[void]$sb.AppendLine("## Reference gate (full tree baseline vs this subset)")
[void]$sb.AppendLine("verdict: $verdict")
if (@($introduced).Count -eq 0) {
  [void]$sb.AppendLine("  no NEW dangling references")
} else {
  [void]$sb.AppendLine("  NEW dangling references: $(@($introduced).Count)")
  foreach ($d in $introduced) { [void]$sb.AppendLine(("  [{0}] {1}" -f $d.Kind, $d.Ref)) }
}

$text = $sb.ToString()
if ($ReportPath) {
  $rd = Split-Path $ReportPath -Parent
  if ($rd -and -not (Test-Path $rd)) { New-Item -ItemType Directory -Path $rd -Force | Out-Null }
  [System.IO.File]::WriteAllText($ReportPath, $text, [System.Text.Encoding]::UTF8)
}
Write-Output $text
if ($verdict -eq 'FAIL') { exit 1 }
exit 0
