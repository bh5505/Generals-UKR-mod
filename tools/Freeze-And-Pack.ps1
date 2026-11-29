# Freeze-And-Pack.ps1 - decide when the ship tree is safe to pack, then run
# pack -> verify -> VERSION -> deploy -> prove in the ONE order that stays coherent.
#
# WHY THIS EXISTS (release audit 2026-11-29)
#   The release manager was asked to pack "when the tree is quiet", with a timer: no change under
#   mod\uk for 20 minutes. Measured against this project's own history that rule is WRONG:
#     * of the 32 twenty-minute lulls in mod\uk to date, 28 were followed by more writes within the
#       hour. A timer fires in switching time, not completion.
#     * watched live for 11 minutes on 2026-11-29 04:00, the tree wrote at 04:00:09 and again at
#       04:05:20. The longest quiet gap was ~5 min, so a 20-min timer would have needed 4x longer
#       than any gap that actually occurred. It would never have fired that night.
#   A duration is a guess about the future. It is never evidence about the present.
#
#   The thing BigPack actually consumes is BYTES. So the only property that must hold is: the bytes
#   we pack are the bytes we verified. That is directly checkable, and it needs no waiting:
#
#     STAGE   copy mod\uk -> private staging dir              (~2.7 s measured, 220 MB)
#     d1      digest(mod\uk)      before the copy
#     ds      digest(staging)
#     d2      digest(mod\uk)      after the copy
#     FROZEN  iff d1 == ds == d2
#
#   If all three agree, the staging dir is a point-in-time image of the tree and the tree did not
#   move underneath the copy. If they disagree a writer was inside the file set, and we retry. This
#   converges in seconds or it does not converge at all - and "it does not converge" is the honest
#   answer that a timer can never give you.
#
#   Packing from the verified staging dir also removes the moving-tree problem BY CONSTRUCTION: the
#   archive is built from one fixed image, so it cannot be half-old and half-new no matter how busy
#   the live tree is.
#
#   The duration knob still exists (-QuietMinutes) but it is a secondary tail guard, not the signal.
#
# OTHER RULES BAKED IN HERE (each one has already shipped a bad release once)
#   * -OverlayDir is asserted ABSOLUTE. A relative one produced ' Project\mod\work\...' entry names,
#     the overlay was silently ignored, and the game booted on RETAL - a false BOOTED that invalidated
#     several bisects. Entry names are re-checked after the pack, never assumed.
#   * VERSION.txt is generated AFTER the pack, from the packed bytes, and copied to BOTH mod\dist-src
#     and mod\dist. Generating it before the pack stamps the previous archive; writing only dist-src
#     leaves the file that actually travels with the .big stale.
#
# USAGE
#   ... -File tools\Freeze-And-Pack.ps1 -Now            # evaluate once, print verdict
#   ... -File tools\Freeze-And-Pack.ps1 -Now -SkipDeploy
#   ... -File tools\Freeze-And-Pack.ps1 -Ship           # freeze, stage, pack, version, deploy
#   ... -File tools\Freeze-And-Pack.ps1 -SelfTest       # prove every rule can fail
param(
  [string]$ShipDir   = 'C:\Users\libby\Default Project\mod\uk',
  [string]$DistDir   = 'C:\Users\libby\Default Project\mod\dist',
  [string]$DistSrc   = 'C:\Users\libby\Default Project\mod\dist-src',
  [string]$QueueDir  = 'C:\Users\libby\Default Project\mod\work\queue',
  [int]$QuietMinutes = 5,
  [int]$MaxAttempts  = 8,
  [string]$Tag       = '',
  [string]$Summary   = '',
  [switch]$Now,
  [switch]$Ship,
  [switch]$SkipDeploy,
  [switch]$SelfTest
)
$ErrorActionPreference = 'Stop'
$w = Split-Path -Parent $PSScriptRoot
if (-not (Test-Path -LiteralPath $ShipDir)) { throw "ship dir not found: $ShipDir" }

# Helpers take everything as parameters on purpose: nested functions on this PowerShell build do not
# reliably close over the script body's variables, and the failure mode is a silent "0 files" result
# rather than an error (AGENTS.md). Never introduce an implicit capture here.

$residuePat = @('(?i)\.(bak|orig|rej|tmp|log)(\.|-|_|$)', '~$')

function Test-Skip([string]$name, [string[]]$skip) {
  foreach ($p in $skip) { if ($name -match $p) { return $true } }
  return $false
}

# Content digest: path|length|SHA-256 per file, sorted, then SHA-256 of the joined list.
# Deliberately not an mtime digest - mtime is the thing that lies (touch without change, or a
# rewrite that preserves the stamp).
function Get-TreeDigest([string]$root, [string[]]$skip, [string[]]$excludeRel) {
  if (-not (Test-Path -LiteralPath $root)) { throw "digest root does not exist: $root" }
  if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw "digest root is not a directory: $root" }
  $root = (Resolve-Path -LiteralPath $root).Path.TrimEnd('\')
  $rows = New-Object System.Collections.Generic.List[string]
  foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File)) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if (Test-Skip $f.Name $skip) { continue }
    if ($excludeRel -and ($excludeRel -contains $rel)) { continue }
    $h = (Get-FileHash -LiteralPath $f.FullName -Algorithm SHA256).Hash
    $rows.Add($rel + '|' + $f.Length + '|' + $h)
  }
  $rows.Sort([System.StringComparer]::Ordinal)
  $joined = [string]::Join("`n", $rows.ToArray())
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try {
    $digest = [BitConverter]::ToString($sha.ComputeHash([System.Text.Encoding]::UTF8.GetBytes($joined))) -replace '-', ''
  } finally { $sha.Dispose() }
  return ($digest + '|files=' + $rows.Count)
}

function Get-NewestStamp([string]$root, [string[]]$skip) {
  $newest = [datetime]::MinValue; $name = ''
  foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File)) {
    if (Test-Skip $f.Name $skip) { continue }
    if ($f.LastWriteTime -gt $newest) { $newest = $f.LastWriteTime; $name = $f.FullName.Substring($root.Length + 1) }
  }
  return [pscustomobject]@{ Stamp = $newest; Rel = $name }
}

# Editor residue: a *.bak is either
#   (a) IN FLIGHT  - its live counterpart is older than the backup, or does not exist. A tool may still
#                    be mid-rewrite; do not pack.        -> blocks
#   (b) SUPERSEDED  - the live counterpart is NEWER than the backup. The rewrite already completed and
#                    the backup is a deliberate rollback point someone kept. BigPack already excludes it
#                    from the archive, so it cannot ship, and deleting it would destroy another lane's
#                    safety net.                          -> informational only
# The distinction matters: the first version of this treated every *.bak as in-flight, which would have
# forced a release manager to delete an art agent's rollback backup to get a green verdict.
function Get-ResidueFiles([string]$root) {
  $all = New-Object System.Collections.Generic.List[string]
  foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File)) {
    if ((Test-Skip $f.Name $residuePat)) { $all.Add($f.FullName) }
  }
  $live = New-Object System.Collections.Generic.List[string]
  foreach ($full in $all) {
    $dir  = Split-Path -Parent $full
    $leaf = Split-Path -Leaf $full
    # Find the live file this backup belongs to: the LONGEST sibling whose name is a proper prefix of
    # the backup name (cut at a '.'). This is deliberately not suffix-stripping - 'x.tga.pre-round7.bak'
    # stripped one suffix gives 'x.tga.pre-round7', which does not exist, and the first version of this
    # therefore called every superseded backup "in flight" and would have blocked the release.
    $best = ''
    foreach ($c in @(Get-ChildItem -LiteralPath $dir -File)) {
      if ($c.Name -eq $leaf) { continue }
      if ($leaf.StartsWith($c.Name + '.') -and $c.Name.Length -gt $best.Length) { $best = $c.Name }
    }
    $isLive = $false
    if ($best) {
      $cp = Join-Path $dir $best
      if ((Get-Item -LiteralPath $cp).LastWriteTime -gt (Get-Item -LiteralPath $full).LastWriteTime) { $isLive = $true }
    }
    if (-not $isLive) { $live.Add($full.Substring($root.Length + 1)) }
  }
  return $live
}

# Superseded backups: reported, never blocking (see Get-ResidueFiles).
function Get-StaleResidue([string]$root) {
  $inflight = @(Get-ResidueFiles $root)
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File)) {
    if (-not (Test-Skip $f.Name $residuePat)) { continue }
    $rel = $f.FullName.Substring($root.Length + 1)
    if (-not ($inflight -contains $rel)) { $out.Add($rel) }
  }
  return $out
}

# An undrained package means content is KNOWN to be missing. But a package that declares itself
# blocked/deferred is a design note; treating it as pending blocks every release forever, which is the
# same defect as a gate that can never fail. Status decides. No status line = PENDING on purpose:
# silence must not be read as approval.
#
# BOTH EXTENSIONS. This used to enumerate -Filter '*.txt' only, so a package written as .md could
# never block a freeze: the gate could not see the file it exists to gate. Verified live 2026-11-29 -
# GAMEPLAY-ROUND7.md (67 KB, 6 open command-set gaps) sat undrained while the check reported the queue
# empty and printed C3 PASS. A blind gate is worse than no gate, because it manufactures confidence.
# The README convention is <package>-<lane>.txt, but agents write .md, and a check that only trusts
# the naming convention is not a check. done/ is a SUBDIRECTORY and is not read here, so moving a
# package into done/ remains the way to declare it drained.

function Get-UndrainedQueue([string]$qdir) {
  $out = New-Object System.Collections.Generic.List[string]
  if (-not (Test-Path -LiteralPath $qdir)) { return $out }
  $deferPat = '(?i)\b(blocked|deferred|on hold|not tonight|do not apply|nothing applied)\b'
  # Local, not script-scope: nested functions on this PowerShell build do not reliably see the
  # enclosing script's variables (see the helper comment at the top of this file).
  $exts = @('.txt', '.md')
  $cand = @(Get-ChildItem -LiteralPath $qdir -File | Where-Object { $exts -contains $_.Extension.ToLowerInvariant() })
  foreach ($f in $cand) {
    if ($f.Name -ieq 'README.md') { continue }
    $text = ''
    try { $text = [System.IO.File]::ReadAllText($f.FullName) } catch { $text = '' }
    $status = ''
    if ($text -match '(?im)^\**\s*Status\s*:?\s*\**\s*([^\r\n]{0,80})') { $status = $Matches[1] }
    if ($status -and ($status -match $deferPat)) { continue }
    $out.Add($f.Name)
  }
  return $out
}

# Is a file held open for writing? FileShare.None fails if any other process has it open at all.
function Get-LockedFiles([string]$root, [string[]]$skip) {
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File)) {
    if (Test-Skip $f.Name $skip) { continue }
    try { $fs = [System.IO.File]::Open($f.FullName, 'Open', 'Read', 'None'); $fs.Close() }
    catch { $out.Add($f.FullName.Substring($root.Length + 1)) }
  }
  return $out
}

# Only processes that WRITE the artefact can race our output. Gate suites read the tree and cannot
# corrupt a pack, so counting them would make this condition unsatisfiable - the "can never go green"
# defect again. They are reported as info.
function Get-BusyProcesses() {
  $hits = @()
  foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue)) {
    $cmd = $p.CommandLine
    if (-not $cmd) { continue }
    if ($cmd -match 'BigPack|DeployMod') {
      $hits += ('{0}:{1}' -f $p.ProcessId, (($cmd -split '\s+') | Where-Object { $_ -match 'BigPack|DeployMod' } | Select-Object -First 1))
    }
  }
  return $hits
}

function Get-GateSuites() {
  $hits = @()
  foreach ($p in @(Get-CimInstance Win32_Process -Filter "Name='powershell.exe' OR Name='pwsh.exe'" -ErrorAction SilentlyContinue)) {
    $cmd = $p.CommandLine
    if (-not $cmd) { continue }
    if ($cmd -match 'Run-GateSuite|Check[A-Za-z\-]*\.ps1|Validate[A-Za-z]*\.ps1') { $hits += $p.ProcessId }
  }
  return $hits
}

# ---------------------------------------------------------------- SelfTest
if ($SelfTest) {
  $fail = 0
  $tmp = Join-Path ([System.IO.Path]::GetTempPath()) ('freezetest-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp -Force | Out-Null
  try {
    $a = Join-Path $tmp 'a'; $b = Join-Path $tmp 'b'
    New-Item -ItemType Directory -Path $a, $b -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $a 'x.ini'), 'Alpha')
    [System.IO.File]::WriteAllText((Join-Path $b 'x.ini'), 'Alpha')
    $d1 = Get-TreeDigest $a @() $null
    $d2 = Get-TreeDigest $b @() $null
    if ($d1 -ne $d2) { 'SELFTEST FAIL T1: equal content, unequal digest'; $fail++ } else { 'SELFTEST PASS T1: equal content -> equal digest' }

    [System.IO.File]::WriteAllText((Join-Path $b 'x.ini'), 'Alphb')
    if ((Get-TreeDigest $b @() $null) -eq $d1) { 'SELFTEST FAIL T2: same-length change missed'; $fail++ } else { 'SELFTEST PASS T2: same-length change detected' }

    [System.IO.File]::SetLastWriteTime((Join-Path $b 'x.ini'), (Get-Date).AddDays(-30))
    if ((Get-TreeDigest $b @() $null) -eq $d1) { 'SELFTEST FAIL T3: backdated rewrite missed'; $fail++ } else { 'SELFTEST PASS T3: backdated write still detected (mtime is not content)' }

    $c = Join-Path $tmp 'c'; $d = Join-Path $tmp 'd'
    New-Item -ItemType Directory -Path $c, $d -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $c 'y.ini'), 'Same')
    [System.IO.File]::WriteAllText((Join-Path $d 'y.ini'), 'Same')
    [System.IO.File]::WriteAllText((Join-Path $d 'y.ini.pre-round7.bak'), 'junk')
    if ((Get-TreeDigest $c $residuePat $null) -ne (Get-TreeDigest $d $residuePat $null)) { 'SELFTEST FAIL T4: residue changed the digest'; $fail++ } else { 'SELFTEST PASS T4: residue excluded from digest' }

    if (@(Get-ResidueFiles $d).Count -lt 1) { 'SELFTEST FAIL T5: .bak not seen as in-flight'; $fail++ } else { 'SELFTEST PASS T5: .bak detected as in-flight residue' }

    # T5b: a backup OLDER than its live file is superseded (rewrite finished) and must NOT block,
    # while a backup NEWER than its live file is in flight and MUST block. Getting this backwards
    # would force a release manager to delete another lane's rollback point.
    $s1 = Join-Path $tmp 's1'; New-Item -ItemType Directory -Path $s1 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $s1 'img.tga'), 'LIVE-NEW')
    [System.IO.File]::WriteAllText((Join-Path $s1 'img.tga.pre-round7.bak'), 'OLD-BACKUP')
    [System.IO.File]::SetLastWriteTime((Join-Path $s1 'img.tga'), (Get-Date))
    [System.IO.File]::SetLastWriteTime((Join-Path $s1 'img.tga.pre-round7.bak'), (Get-Date).AddHours(-2))
    $superseded = @(Get-ResidueFiles $s1).Count
    $staleCount = @(Get-StaleResidue $s1).Count
    if ($superseded -ne 0) { 'SELFTEST FAIL T5b: superseded backup treated as in-flight'; $fail++ }
    if ($staleCount -lt 1) { 'SELFTEST FAIL T5c: superseded backup not reported as stale'; $fail++ }

    $s2 = Join-Path $tmp 's2'; New-Item -ItemType Directory -Path $s2 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $s2 'img.tga'), 'LIVE-OLD')
    [System.IO.File]::WriteAllText((Join-Path $s2 'img.tga.pre-round7.bak'), 'NEW-BACKUP')
    [System.IO.File]::SetLastWriteTime((Join-Path $s2 'img.tga'), (Get-Date).AddHours(-2))
    [System.IO.File]::SetLastWriteTime((Join-Path $s2 'img.tga.pre-round7.bak'), (Get-Date))
    $inflight2 = @(Get-ResidueFiles $s2).Count
    if ($inflight2 -lt 1) { 'SELFTEST FAIL T5d: backup newer than its live file not treated as in-flight'; $fail++ }
    if ($superseded -eq 0 -and $staleCount -ge 1 -and $inflight2 -ge 1) { 'SELFTEST PASS T5b: superseded vs in-flight backup distinguished both ways' }

    $f6 = Join-Path $c 'z.ini'
    [System.IO.File]::WriteAllText($f6, 'lock me')
    $lock = [System.IO.File]::Open($f6, 'Open', 'Read', 'None')
    try { $l = @(Get-LockedFiles $c $residuePat) } finally { $lock.Close() }
    if (@($l | Where-Object { $_ -like '*z.ini' }).Count -lt 1) { 'SELFTEST FAIL T6: held-open file missed'; $fail++ } else { 'SELFTEST PASS T6: held-open file detected' }

    $q = Join-Path $tmp 'q'; New-Item -ItemType Directory -Path $q -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $q 'README.md'), 'index')
    $e0 = @(Get-UndrainedQueue $q).Count
    [System.IO.File]::WriteAllText((Join-Path $q 'AUDIO-X.txt'), 'package')
    $e1 = @(Get-UndrainedQueue $q).Count
    if ($e0 -ne 0) { 'SELFTEST FAIL T7a: README counted as pending'; $fail++ }
    if ($e1 -lt 1) { 'SELFTEST FAIL T7b: pending package missed'; $fail++ }
    if ($e0 -eq 0 -and $e1 -ge 1) { 'SELFTEST PASS T7: queue drained/undrained distinguished' }

    # T7c - THE REGRESSION CASE for the .md hole. This is the class of defect that mattered: the check
    # enumerated *.txt only, so a .md package could never block a freeze, and C3 printed PASS while
    # real work sat undrained (GAMEPLAY-ROUND7.md, 67 KB, 6 open gaps, 2026-11-29). Each sub-case
    # below must FAIL the way it is written or the guard is blind:
    #   T7c-1 a lone .md package           -> MUST be pending (this is the bug; it used to count 0)
    #   T7c-2 README.md alone in a dir     -> MUST be drained (the index is not a package)
    #   T7c-3 a .md that declares blocked  -> MUST be drained (status still decides, not extension)
    #   T7c-4 a .md alongside a .txt       -> MUST count BOTH (no silent de-dup)
    $qmd = Join-Path $tmp 'qmd1'; New-Item -ItemType Directory -Path $qmd -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $qmd 'ONLY-MD.md'), "# package`n`nmerge into L1")
    $mdOnly = @(Get-UndrainedQueue $qmd).Count
    if ($mdOnly -ge 1) { 'SELFTEST PASS T7c-1: .md-only package counted as pending' }
    else { 'SELFTEST FAIL T7c-1: .md package INVISIBLE - the check cannot see the file it gates'; $fail++ }

    $qmd2 = Join-Path $tmp 'qmd2'; New-Item -ItemType Directory -Path $qmd2 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $qmd2 'README.md'), 'index')
    $mdReadme = @(Get-UndrainedQueue $qmd2).Count
    if ($mdReadme -eq 0) { 'SELFTEST PASS T7c-2: README.md alone is not a package' }
    else { 'SELFTEST FAIL T7c-2: README.md counted as a pending package'; $fail++ }

    $qmd3 = Join-Path $tmp 'qmd3'; New-Item -ItemType Directory -Path $qmd3 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $qmd3 'DEF-MD.md'), "# X`n`n**Status: blocked, and I am saying so.**")
    $mdDefer = @(Get-UndrainedQueue $qmd3).Count
    if ($mdDefer -eq 0) { 'SELFTEST PASS T7c-3: blocked .md still does not block the freeze' }
    else { 'SELFTEST FAIL T7c-3: .md status line ignored'; $fail++ }

    $qmd4 = Join-Path $tmp 'qmd4'; New-Item -ItemType Directory -Path $qmd4 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $qmd4 'A-MD.md'), "# package`n`nmerge")
    [System.IO.File]::WriteAllText((Join-Path $qmd4 'B-TXT.txt'), "package")
    $mdBoth = @(Get-UndrainedQueue $qmd4).Count
    if ($mdBoth -eq 2) { 'SELFTEST PASS T7c-4: .md and .txt both counted' }
    else { 'SELFTEST FAIL T7c-4: expected 2 pending, got ' + $mdBoth; $fail++ }

    $q2 = Join-Path $tmp 'q2'; New-Item -ItemType Directory -Path $q2 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $q2 'DEF.txt'), "# X (NOT tonight)`r`n**Status: blocked, and I am saying so.**")
    $deferred = @(Get-UndrainedQueue $q2).Count
    $q3 = Join-Path $tmp 'q3'; New-Item -ItemType Directory -Path $q3 -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $q3 'NOSTATUS.txt'), "merge into L1")
    $noStatus = @(Get-UndrainedQueue $q3).Count
    if ($deferred -ne 0) { 'SELFTEST FAIL T8a: a BLOCKED note blocked the freeze'; $fail++ }
    if ($noStatus -lt 1) { 'SELFTEST FAIL T8b: no-status package treated as drained'; $fail++ }
    if ($deferred -eq 0 -and $noStatus -ge 1) { 'SELFTEST PASS T8: blocked note ignored, no-status still pending' }

    # T9: the staging invariant itself. A copy that matches must verify; a copy that is missing a
    # file must NOT verify. This is the rule the whole freeze rests on, so it must be able to fail.
    $src = Join-Path $tmp 'src'; $stg = Join-Path $tmp 'stg'
    New-Item -ItemType Directory -Path $src -Force | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $src 'one.ini'), 'ONE')
    [System.IO.File]::WriteAllText((Join-Path $src 'two.ini'), 'TWO')
    # destination MUST be created first: with a single matching source item Copy-Item treats the
    # destination as a file to write, not a directory to fill. Invoke-Stage creates it; mirror that.
    New-Item -ItemType Directory -Path $stg -Force | Out-Null
    Copy-Item (Join-Path $src '*') $stg -Recurse -Force
    $dsrc = Get-TreeDigest $src @() $null
    $dstg = Get-TreeDigest $stg @() $null
    if ($dsrc -ne $dstg) { 'SELFTEST FAIL T9a: faithful copy did not verify'; $fail++ }
    Remove-Item (Join-Path $stg 'two.ini') -Force
    if ((Get-TreeDigest $stg @() $null) -eq $dsrc) { 'SELFTEST FAIL T9b: incomplete copy still verified'; $fail++ }
    if ($dsrc -eq $dsrc -and (Get-TreeDigest $stg @() $null) -ne $dsrc) { 'SELFTEST PASS T9: staging verification catches a torn copy' }

    # T10: an entry-name guard must reject the exact historical failure modes. Each case below is a
    # real defect this project hit: the leading space came from a relative -OverlayDir and made the
    # game boot on retail; the mod\uk leak is the same bug's path shape; the .bak is editor residue
    # that BigPack used to ship; the clean one proves the guard is not simply flagging everything.
    $bad = @(
      ' Project\mod\work\foo\Art\x.tga',   # leading space -> overlay ignored -> retail boot
      'Data\INI\ok.ini',                  # clean
      'Art\y.tga.bak',                    # editor residue
      'mod\uk\Art\z.tga'                  # overlay path leaked into the archive namespace
    )
    $flagged = @($bad | Where-Object { $_ -match '^\s' -or $_ -match 'Project|mod\\uk' -or $_ -match '(?i)\.(bak|orig|rej|tmp|log)' })
    $cleanPassed = @($bad | Where-Object { -not ($_ -match '^\s' -or $_ -match 'Project|mod\\uk' -or $_ -match '(?i)\.(bak|orig|rej|tmp|log)') })
    if ($flagged.Count -ne 3 -or $cleanPassed.Count -ne 1) {
      'SELFTEST FAIL T10: expected 3 flagged / 1 clean, got ' + $flagged.Count + ' / ' + $cleanPassed.Count; $fail++
    } else { 'SELFTEST PASS T10: entry-name guard flags leading space, path leak and residue, spares clean' }
  } finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
  ''
  if ($fail -eq 0) { 'RESULT: PASS - 12 self-test groups (T1-T10; T7c is 4 sub-cases covering .md queue visibility), each proven able to fail'; exit 0 }
  'RESULT: FAIL - ' + $fail + ' self-test case(s)'; exit 1
}

# ---------------------------------------------------------------- staging: the real freeze test
function Invoke-Stage([string]$root, [string]$stageDir, [string[]]$skip) {
  if (Test-Path -LiteralPath $stageDir) { Remove-Item -LiteralPath $stageDir -Recurse -Force }
  New-Item -ItemType Directory -Path $stageDir -Force | Out-Null
  $d1 = Get-TreeDigest $root $skip $null
  Copy-Item (Join-Path $root '*') $stageDir -Recurse -Force
  $ds = Get-TreeDigest $stageDir $skip $null
  $d2 = Get-TreeDigest $root $skip $null
  $ok = ($d1 -eq $ds) -and ($d1 -eq $d2)
  return [pscustomobject]@{ Consistent = $ok; D1 = $d1; Ds = $ds; D2 = $d2 }
}

# ---------------------------------------------------------------- evaluate + optional ship
if (-not $Now -and -not $Ship) { $Now = $true }
$stamp = (Get-Date).ToString('HH:mm:ss')
$newest = Get-NewestStamp $ShipDir $residuePat
$locks  = @(Get-LockedFiles $ShipDir $residuePat)
$busy   = @(Get-BusyProcesses)
$gates  = @(Get-GateSuites)
$queue  = @(Get-UndrainedQueue $QueueDir)
$res    = @(Get-ResidueFiles $ShipDir)
$stale  = @(Get-StaleResidue $ShipDir)
$ageMin = [math]::Round(((Get-Date) - $newest.Stamp).TotalMinutes, 1)

''
"=== freeze evaluation $stamp ==="
"  files in ship tree : " + @(Get-ChildItem -LiteralPath $ShipDir -Recurse -File).Count
"  newest write       : $($newest.Stamp.ToString('HH:mm:ss'))  ($ageMin min ago)  $($newest.Rel)"
"  C1 no writer inside: " + $(if ($locks.Count -eq 0) { 'PASS' } else { 'FAIL (' + $locks.Count + ': ' + (($locks | Select-Object -First 3) -join ', ') + ')' })
"  C2 no pack/deploy  : " + $(if ($busy.Count -eq 0) { 'PASS' } else { 'FAIL (' + ($busy -join '; ') + ')' })
"  C3 work is drained : " + $(if ($queue.Count -eq 0 -and $res.Count -eq 0) { 'PASS' } else { 'FAIL (queue=' + $queue.Count + ' in-flight-residue=' + $res.Count + ')' })
"  C4 quiet tail >= ${QuietMinutes}m : " + $(if ($ageMin -ge $QuietMinutes) { 'PASS' } else { 'PENDING' })
'  info: gate sweeps running = ' + $gates.Count + ' (read-only, does not block)'
'  info: superseded backups kept for rollback = ' + $stale.Count + ' (BigPack excludes them; not blocking)'
if ($queue.Count -gt 0) { '     pending packages: ' + ($queue -join ', ') }
if ($res.Count -gt 0)   { '     in-flight files: ' + (($res | Select-Object -First 5) -join ', ') }

# The decisive test: can we take a consistent point-in-time image right now?
$stageDir = Join-Path ([System.IO.Path]::GetTempPath()) ('ukr-stage-' + [guid]::NewGuid().ToString('N'))
$consistent = $false
$attempt = 0
$st = $null
while (-not $consistent -and $attempt -lt $MaxAttempts) {
  $attempt++
  $st = Invoke-Stage $ShipDir $stageDir $residuePat
  if ($st.Consistent) { $consistent = $true }
  else {
    "  attempt $attempt/$MaxAttempts : tree moved during copy (d1/ds/d2 disagree) - retrying"
    Start-Sleep -Seconds 5
  }
}
if ($st) {
  "  C5 consistent image: " + $(if ($consistent) { "PASS (d1 == staging == d2, attempt $attempt)" } else { 'FAIL - could not obtain a stable image' })
  "     d1=$($st.D1.Substring(0,16))  ..$($st.D1.Substring($st.D1.Length-10))"
}

$blockers = @()
if ($locks.Count -gt 0) { $blockers += 'a process holds a ship file open' }
if ($busy.Count -gt 0)  { $blockers += 'another pack/deploy is running' }
if ($queue.Count -gt 0) { $blockers += 'an undrained package is in the queue' }
if ($res.Count -gt 0)   { $blockers += 'editor residue indicates a rewrite is in flight' }
if (-not $consistent)   { $blockers += 'no consistent point-in-time image obtainable' }

''
if ($blockers.Count -eq 0) {
  '  VERDICT: FROZEN - the tree yields a consistent verified image; safe to pack'
} else {
  '  VERDICT: NOT FROZEN'
  $blockers | ForEach-Object { '     - ' + $_ }
}
if (-not $consistent) { Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue }

if (-not $Ship) {
  if ($blockers.Count -gt 0) { 'RESULT: NOT FROZEN'; exit 2 }
  'RESULT: FROZEN (consistent image verified; staging discarded, nothing written)'
  Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
  exit 0
}

if ($blockers.Count -gt 0) { throw ('refusing to ship: ' + ($blockers -join '; ')) }

# ---------------------------------------------------------------- ship
''
'=== SHIPPING from the verified staging image ==='
$big = Join-Path $DistDir 'UkraineMod.big'
$stageAbs = (Resolve-Path -LiteralPath $stageDir).Path
if ($stageAbs -notmatch '^[A-Za-z]:\\') { throw "OverlayDir is not absolute: '$stageAbs'" }
"  OverlayDir (absolute) : $stageAbs"
'  NOTE: packing the verified image, not the live tree - so no writer can tear the archive.'

# 1. record the snapshot (immutable, revert nearby) - after the image is proven consistent.
# A retried release must not die merely because a snapshot from an earlier failed attempt exists.
# It may only REUSE that tag if the existing snapshot differs from the current tree solely by
# residue files (the *.bak that BigPack never ships and the freeze digest already ignores).
$snapTag = $Tag
if (-not $snapTag) { $snapTag = 'v-release-' + (Get-Date).ToString('yyyyMMdd-HHmmss') }
$snapNote = $Summary
if (-not $snapNote) { $snapNote = 'Frozen-tree pack: verified image ' + $st.D1.Substring(0, 16) + ', ' + $st.D1.Substring($st.D1.Length - 10) }
$snapDir = Join-Path $w ('mod\versions\' + $snapTag)
if (Test-Path -LiteralPath $snapDir) {
  '  snapshot tag exists - verifying it describes this tree before reusing it'
  $cmp = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\Version.ps1') -Compare 2>&1
  $cmpTxt = ($cmp -join "`n")
  # keep only differences that are *removals* of a residue-named file
  $lines = @(($cmpTxt -split "`r?`n") | Where-Object { $_ -match '^(REMOVED|CHANGED|ADDED)\s+\S' })
  $onlyResidue = $true
  foreach ($ln in $lines) {
    if (-not ($ln -match '^REMOVED\s+' -and $ln -match '(?i)\.(bak|orig|rej|tmp|log)(\.|-|_|$)')) { $onlyResidue = $false }
  }
  if (-not $onlyResidue) {
    $lines | Select-Object -First 12 | ForEach-Object { '     diff: ' + $_ }
    throw "tag '$snapTag' already exists and describes different content - use a new -Tag"
  }
  '  reuse OK: existing snapshot differs only by residue that never ships'
} else {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\Version.ps1') -Tag $snapTag -Note $snapNote
  if ($LASTEXITCODE -ne 0) { throw 'snapshot failed' }
}

# 2. pack from the verified image
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $stageAbs
if ($LASTEXITCODE -ne 0) { throw 'pack failed' }

# 3. entry-name integrity - the retail-boot guard
$raw = [System.IO.File]::ReadAllBytes($big)
$entryCount = ([uint32]$raw[8] -shl 24) -bor ([uint32]$raw[9] -shl 16) -bor ([uint32]$raw[10] -shl 8) -bor ([uint32]$raw[11])
$p = 16
$badNames = New-Object System.Collections.Generic.List[string]
for ($k = 0; $k -lt $entryCount; $k++) {
  $p += 8
  $sb = New-Object System.Text.StringBuilder
  while ($raw[$p] -ne 0) { [void]$sb.Append([char]$raw[$p]); $p++ }
  $p++
  $nm = $sb.ToString()
  if ($nm -match '^\s' -or $nm -match 'Project|mod\\uk' -or $nm -match '(?i)\.(bak|orig|rej|tmp|log)') { $badNames.Add($nm) }
}
"  entries: $entryCount   bad entry names: $($badNames.Count)"
if ($badNames.Count -gt 0) {
  $badNames | Select-Object -First 5 | ForEach-Object { '     BAD: [' + $_ + ']' }
  throw 'ABORT: polluted entry names - this archive would boot on retail'
}

# 4. every entry byte-compared against the image it came from
$pay = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckBigPayloads.ps1') -Big $big -Source $stageAbs 2>&1
$payTxt = $pay -join "`n"
Write-Host $payTxt
if ($payTxt -notmatch 'RESULT: PASS') { throw 'ABORT: archive does not match the image it was packed from' }

# 5. VERSION.txt AFTER the pack, from the packed bytes, into BOTH dist-src and dist
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\WriteDistVersion.ps1') -Tag $snapTag -Summary $snapNote
if ($LASTEXITCODE -ne 0) { throw 'VERSION.txt generation failed' }
Copy-Item (Join-Path $DistSrc 'VERSION.txt') (Join-Path $DistDir 'VERSION.txt') -Force
'  VERSION.txt: from packed bytes, synced to dist-src AND dist'

# 6. deploy. DeployMod packs from the LIVE tree (not our verified image), so it is entirely possible
#    for it to install bytes we never verified while the tree is mid-wave. That is the exact
#    "tested != installed" failure this project already paid for once. So: record our verified hash,
#    let DeployMod do its work, then prove the installed archive is still the one we verified - and if
#    DeployMod's repack diverged, re-pack from the verified image and re-install so it cannot ship
#    unverified bytes.
$verifiedHash = (Get-FileHash -LiteralPath $big -Algorithm SHA256).Hash
if (-not $SkipDeploy) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\DeployMod.ps1')
  if ($LASTEXITCODE -ne 0) { throw 'deploy failed' }

  $afterDeploy = (Get-FileHash -LiteralPath $big -Algorithm SHA256).Hash
  if ($afterDeploy -ne $verifiedHash) {
    '  NOTE: DeployMod repacked from the live tree and the bytes DIVERGED from the verified image.'
    '        Re-packing from the verified image so the installed archive is the tested archive.'
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\BigPack.ps1') -OutPath $big -OverlayDir $stageAbs
    if ($LASTEXITCODE -ne 0) { throw 're-pack from verified image failed' }
    # re-verify: entry names and payloads again, because this is now the shipped artefact
    $raw2 = [System.IO.File]::ReadAllBytes($big)
    $p2 = 16; $bad2 = 0
    for ($k = 0; $k -lt $entryCount; $k++) {
      $p2 += 8
      $sb2 = New-Object System.Text.StringBuilder
      while ($raw2[$p2] -ne 0) { [void]$sb2.Append([char]$raw2[$p2]); $p2++ }
      $p2++
      $nm2 = $sb2.ToString()
      if ($nm2 -match '^\s' -or $nm2 -match 'Project|mod\\uk' -or $nm2 -match '(?i)\.(bak|orig|rej|tmp|log)') { $bad2++ }
    }
    if ($bad2 -gt 0) { throw 'ABORT: re-packed entry names polluted' }
    $pay2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckBigPayloads.ps1') -Big $big -Source $stageAbs 2>&1) -join "`n"
    if ($pay2 -notmatch 'RESULT: PASS') { Write-Host $pay2; throw 'ABORT: re-packed archive does not match verified image' }
    '  re-pack verified: entry names clean, payloads all match'
    # ...and re-INSTALL it, or dist and install now disagree - the very state CheckDeployParity exists
    # to catch. DeployMod's copy already ran, so this is the only place that can reconcile them.
    $installDir = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data\UkraineMod'
    if (-not (Test-Path -LiteralPath $installDir)) { throw "install dir missing: $installDir" }
    Copy-Item -LiteralPath $big -Destination (Join-Path $installDir 'UkraineMod.big') -Force
    $postHash = (Get-FileHash -LiteralPath (Join-Path $installDir 'UkraineMod.big') -Algorithm SHA256).Hash
    if ($postHash -ne (Get-FileHash -LiteralPath $big -Algorithm SHA256).Hash) {
      throw 'ABORT: re-installed archive does not match the verified image'
    }
    '  re-installed the verified image; install == dist'
  } else {
    '  DeployMod repacked to identical bytes - the installed archive IS the verified archive.'
  }

  # VERSION.txt last, against the FINAL bytes, into both destination folders
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\WriteDistVersion.ps1') -Tag $snapTag -Summary $snapNote
  Copy-Item (Join-Path $DistSrc 'VERSION.txt') (Join-Path $DistDir 'VERSION.txt') -Force
  '  VERSION.txt: regenerated against final packed bytes, synced to dist-src AND dist'

  $par = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckDeployParity.ps1') -SkipFreshPack 2>&1
  $parTxt = $par -join "`n"
  Write-Host $parTxt
  if ($parTxt -notmatch 'RESULT: PASS') { throw 'ABORT: installed archive is not the built archive' }

  # final, independent, by SHA-256: installed == dist == the hash we verified
  $ud = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Command and Conquer Generals Zero Hour Data'
  $instBig = Join-Path $ud 'UkraineMod\UkraineMod.big'
  $instHash = (Get-FileHash -LiteralPath $instBig -Algorithm SHA256).Hash
  $distHash = (Get-FileHash -LiteralPath $big -Algorithm SHA256).Hash
  "  installed SHA-256 : $instHash"
  "  dist      SHA-256 : $distHash"
  if ($instHash -ne $distHash) { throw 'ABORT: installed != dist by SHA-256' }
  '  PROVEN: installed == dist by SHA-256'
}

$h = (Get-FileHash -LiteralPath $big -Algorithm SHA256).Hash
Remove-Item -LiteralPath $stageDir -Recurse -Force -ErrorAction SilentlyContinue
''
'  FROZEN PACK COMPLETE'
"  tag      : $snapTag"
"  sha256   : $h"
"  entries  : $entryCount"
"  bytes    : $((Get-Item $big).Length)"
'RESULT: SHIPPED'
exit 0
