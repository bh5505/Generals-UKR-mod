# WriteDistVersion.ps1 - generate mod\dist-src\VERSION.txt from the shipped artefact.
#
# WHY THIS EXISTS
#   The readme and VERSION.txt are the only files a friend reads before double-clicking anything.
#   A hand-written "size / date / build" line goes stale the first time anyone re-packs, and a stale
#   version line is how you end up debugging a build nobody is running. So every number in VERSION.txt
#   is read from the files that actually ship, at the moment this script runs. Nothing is remembered.
#
# WHAT IT READS (no content assumptions)
#   mod\dist\UkraineMod.big    - size, SHA-256, BIGF entry count, payload bytes, mtime
#   mod\versions\*\manifest.txt- the newest snapshot tag (by 'created:' stamp) and its 'note:'
#   mod\dist-src\*.ps1 / *.bat / *.md - the friend-facing files, by name
#
# OUTPUT
#   mod\dist-src\VERSION.txt   (ASCII, no BOM; DeployMod.ps1 copies it to mod\dist on every deploy)
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\WriteDistVersion.ps1
#   powershell ... -File tools\WriteDistVersion.ps1 -Tag v1.1-icons-fixed -Summary "one line"
#   powershell ... -File tools\WriteDistVersion.ps1 -Check      # exit 1 if VERSION.txt is stale
#
# The script stays pure ASCII on purpose (project rule 7: Cyrillic only via [char] codepoints).
param(
  [string]$Tag     = '',
  [string]$Summary = '',
  [switch]$Check
)
$ErrorActionPreference = 'Stop'

# ---- locate the project from this script (never a hardcoded user path) ----
$here = $PSScriptRoot
if (-not $here) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$w = Split-Path -Parent $here
if (-not (Test-Path (Join-Path $w 'mod'))) {
  throw "cannot find the project root from '$here' (expected a 'mod' folder one level up)"
}

$bigPath  = Join-Path $w 'mod\dist\UkraineMod.big'
$distSrc  = Join-Path $w 'mod\dist-src'
$verDir   = Join-Path $w 'mod\versions'
$outPath  = Join-Path $distSrc 'VERSION.txt'

if (-not (Test-Path -LiteralPath $bigPath)) {
  throw "the shipped archive is missing: $bigPath (run tools\DeployMod.ps1 first, or pass a packed file)"
}
if (-not (Test-Path -LiteralPath $distSrc)) {
  throw "mod\dist-src is missing: $distSrc"
}

# ---- 1. the archive itself ----
$item = Get-Item -LiteralPath $bigPath
$bytes = $item.Length
$sha   = (Get-FileHash -LiteralPath $bigPath -Algorithm SHA256).Hash
$mtime = $item.LastWriteTime.ToString('yyyy-MM-dd HH:mm:ss')

# Parse the index: "BIGF" | uint32 LE archiveSize | uint32 BE numFiles | uint32 BE dataStart
# index entries: uint32 BE offset | uint32 BE size | NUL-terminated path (backslashes)
# Note the endianness split - only archiveSize is little-endian in this format.
$raw = [System.IO.File]::ReadAllBytes($bigPath)
function Read-BE32([byte[]]$buf, [int]$at) {
  return [uint32]((([uint32]$buf[$at]) -shl 24) -bor (([uint32]$buf[$at + 1]) -shl 16) -bor
                  (([uint32]$buf[$at + 2]) -shl 8) -bor ([uint32]$buf[$at + 3]))
}
$sig = [System.Text.Encoding]::ASCII.GetString($raw, 0, 4)
if ($sig -ne 'BIGF') { throw "not a BIG archive: signature is '$sig', expected 'BIGF'" }
$declared = [int64]$raw[4] + ([int64]$raw[5] * 256) + ([int64]$raw[6] * 65536) + ([int64]$raw[7] * 16777216)
if ($declared -ne $bytes) {
  throw ("archive is truncated or padded: header says {0:N0} bytes, file is {1:N0}" -f $declared, $bytes)
}
$entryCount = [int](Read-BE32 $raw 8)
$cursor = 16
$payload = [int64]0
$w3d = 0; $tex = 0; $wav = 0; $ini = 0
for ($k = 0; $k -lt $entryCount; $k++) {
  $off = Read-BE32 $raw $cursor
  $sz  = Read-BE32 $raw ($cursor + 4)
  $cursor += 8
  $end = $cursor
  while ($end -lt $raw.Length -and $raw[$end] -ne 0) { $end++ }
  $path = [System.Text.Encoding]::ASCII.GetString($raw, $cursor, $end - $cursor)
  $cursor = $end + 1
  $payload += $sz
  $lower = $path.ToLowerInvariant()
  if     ($lower.EndsWith('.w3d')) { $w3d++ }
  elseif ($lower.EndsWith('.tga') -or $lower.EndsWith('.dds')) { $tex++ }
  elseif ($lower.EndsWith('.wav')) { $wav++ }
  elseif ($lower.EndsWith('.ini')) { $ini++ }
}
if ($payload -gt $bytes) { throw "index payload ($payload) exceeds archive size ($bytes)" }

$mib = [math]::Round($bytes / 1MB, 1)

# ---- 2. the newest build tag (by manifest 'created:' stamp, not by name) ----
$tagName = $Tag
$tagDate = ''
$tagNote = ''
# When a tag is passed explicitly, still look up ITS manifest. Otherwise the 'Build tag' line omits the
# created stamp that the auto-detect path adds, so `-Check` (which always recomputes without -Tag)
# reports STALE on a file that is byte-correct - a false positive that trains people to ignore the check.
if ($tagName -and (Test-Path -LiteralPath (Join-Path $verDir $tagName))) {
  $man = Join-Path (Join-Path $verDir $tagName) 'manifest.txt'
  if (Test-Path -LiteralPath $man) {
    foreach ($line in (Get-Content -LiteralPath $man)) {
      if ($line -match '^created:\s*(.+)$') {
        $stamp = [datetime]::MinValue
        if ([datetime]::TryParse($Matches[1].Trim(), [ref]$stamp)) { $tagDate = $stamp.ToString('yyyy-MM-dd HH:mm:ss') }
      }
      if ($line -match '^note:\s*(.+)$') { $tagNote = $Matches[1].Trim() }
    }
  }
}
if (-not $tagName -and (Test-Path -LiteralPath $verDir)) {
  $best = $null
  $bestStamp = [datetime]::MinValue
  foreach ($d in @(Get-ChildItem -LiteralPath $verDir -Directory -ErrorAction SilentlyContinue)) {
    $man = Join-Path $d.FullName 'manifest.txt'
    if (-not (Test-Path -LiteralPath $man)) { continue }
    $stampText = ''
    $noteText  = ''
    foreach ($line in (Get-Content -LiteralPath $man)) {
      if ($line -match '^created:\s*(.+)$') { $stampText = $Matches[1].Trim() }
      if ($line -match '^note:\s*(.+)$')    { $noteText  = $Matches[1].Trim() }
    }
    $stamp = [datetime]::MinValue
    if ($stampText) { [void][datetime]::TryParse($stampText, [ref]$stamp) }
    if ($stamp -gt $bestStamp) { $bestStamp = $stamp; $best = $d; $tagNote = $noteText }
  }
  if ($best) {
    $tagName = $best.Name
    $tagDate = $bestStamp.ToString('yyyy-MM-dd HH:mm:ss')
  }
}
if (-not $tagName) { $tagName = '(untagged)' }
if (-not $Summary) {
  if ($tagNote) { $Summary = $tagNote } else { $Summary = 'No snapshot note available; describe this build before sharing it.' }
}
# one line, always - a multi-line summary makes the file unreadable
$Summary = ($Summary -replace '\r?\n', ' ').Trim()
if ($Summary.Length -gt 220) { $Summary = $Summary.Substring(0, 217) + '...' }

# ---- 3. the friend-facing files that ship beside the archive ----
$shipped = @()
foreach ($f in @(Get-ChildItem -LiteralPath $distSrc -File | Sort-Object Name)) {
  if ($f.Name -eq 'VERSION.txt') { continue }
  $shipped += ('  {0,-26} {1,10:N0} bytes' -f $f.Name, $f.Length)
}

# a copy of the self-check that drifts from tools\ is worse than no copy: it reports a stale verdict
$warnLine = ''
$toolVerify = Join-Path $w 'tools\VerifyInstall.ps1'
$distVerify = Join-Path $distSrc 'VerifyInstall.ps1'
if ((Test-Path -LiteralPath $toolVerify) -and (Test-Path -LiteralPath $distVerify)) {
  $h1 = (Get-FileHash -LiteralPath $toolVerify -Algorithm SHA256).Hash
  $h2 = (Get-FileHash -LiteralPath $distVerify -Algorithm SHA256).Hash
  if ($h1 -ne $h2) {
    $warnLine = 'WARNING: dist-src\VerifyInstall.ps1 differs from tools\VerifyInstall.ps1 - re-copy it'
  }
} elseif ((Test-Path -LiteralPath $toolVerify) -and -not (Test-Path -LiteralPath $distVerify)) {
  $warnLine = 'WARNING: VerifyInstall.ps1 is not in dist-src, so a friend will not receive the self-check'
}

# ---- 3b. does the tag actually describe these bytes? ----
# FOUND 2026-11-29 (release audit): the shipped VERSION.txt read
#     Tag     : v2.21-round6-baseline  (created 03:15:25)
#     Packed  : 2026-11-29 00:52:42
# i.e. it labelled a 00:52 archive with a 03:15 snapshot of the tree. The snapshot it named had 174
# files newer than the archive, so the bundle described work that was NOT in the bytes - including the
# two music tracks. The file was internally consistent (right hash, right size, an existing tag) and
# still wrong, which is why the hash check alone cannot catch it. The only reliable tell is the clock:
# a snapshot cannot describe an archive packed BEFORE the snapshot was taken. Warn, never fail - a
# mid-wave deploy legitimately packs after the last snapshot, and this must not block a release.
# ---- 3b. does the tag actually describe these bytes? ----
$tagDriftLine = ''
if ($tagDate) {
  $tagStampDt = [datetime]::MinValue
  if ([datetime]::TryParse($tagDate, [ref]$tagStampDt)) {
    if ($item.LastWriteTime -lt $tagStampDt) {
      $mins = [int](($tagStampDt - $item.LastWriteTime).TotalMinutes)
      $tagDriftLine = ('NOTE: archive was packed {0} min BEFORE the tag "{1}" was created, so this tag describes a NEWER tree than these bytes - repack before shipping.' -f $mins, $tagName)
    }
  }
}

# ---- 4. compose ----
$lines = @(
  'UkraineMod - distribution version',
  ('=' * 68),
  ('Tag        : ' + $tagName),
  ('Generated  : ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' (local)'),
  ('Summary    : ' + $Summary),
  '',
  'Archive    : UkraineMod.big',
  ('Size       : {0:N0} bytes ({1} MiB)' -f $bytes, $mib),
  ('SHA-256    : ' + $sha),
  ('Entries    : {0:N0} (payload {1:N0} bytes)' -f $entryCount, $payload),
  ('Content    : {0:N0} models (.w3d), {1:N0} textures, {2:N0} EVA clips (.wav), {3:N0} ini files' -f $w3d, $tex, $wav, $ini),
  ('Packed     : ' + $mtime),
  ('Build tag  : ' + $tagName + $(if ($tagDate) { ' (' + $tagDate + ')' } else { '' })),
  '',
  'Ships with the archive:'
)
# $shipped is itself an array; += flattens it into the list instead of nesting an Object[] here
$lines += $shipped
$lines += ''
if ($warnLine) { $lines += $warnLine; $lines += '' }
if ($tagDriftLine) { $lines += $tagDriftLine; $lines += '' }
$lines += 'This file is generated by tools\WriteDistVersion.ps1 from the files above.'
$lines += 'Do not hand-edit: re-run the script after any repack or readme change.'
$text = ($lines -join "`r`n") + "`r`n"

# ---- 5. write, or check-only ----
if ($Check) {
  if (-not (Test-Path -LiteralPath $outPath)) {
    Write-Host 'VERSION.txt is MISSING - run tools\WriteDistVersion.ps1' -ForegroundColor Red
    exit 1
  }
  $existing = [System.IO.File]::ReadAllText($outPath)
  # Positive assertions first: the numbers in the file MUST describe the archive on disk. These are the
  # claims that make a stamp stale, and they are checked by value rather than by whole-file string
  # comparison, so a prose change cannot mask a wrong hash.
  $stale = @()
  if ($existing -notmatch [regex]::Escape($sha)) { $stale += "SHA-256 line does not match the archive ($sha)" }
  if ($existing -notmatch [regex]::Escape(('{0:N0} bytes' -f $bytes))) { $stale += "Size line does not match the archive ($bytes)" }
  if ($existing -notmatch [regex]::Escape(('{0:N0}' -f $entryCount))) { $stale += "Entries line does not match the archive ($entryCount)" }
  if ($existing -notmatch [regex]::Escape($mtime)) { $stale += "Packed line does not match the archive mtime ($mtime)" }
  # Then structural comparison, ignoring the two free-text fields. 'Generated' ticks every minute, and
  # 'Summary' is prose that the caller may legitimately supply via -Summary; without excluding it a file
  # written with -Summary could NEVER pass -Check, which is a check that can only ever be red.
  $norm = { param($t) (($t -split "`r?`n") | Where-Object { $_ -notmatch '^(Generated|Summary)\s*:' }) -join "`n" }
  if ((& $norm $existing) -ne (& $norm $text)) { $stale += 'file content differs from the regenerated form (beyond Generated/Summary)' }
  if ($stale.Count -gt 0) {
    $stale | ForEach-Object { Write-Host ('  ' + $_) -ForegroundColor Red }
    Write-Host 'VERSION.txt is STALE - run tools\WriteDistVersion.ps1' -ForegroundColor Red
    exit 1
  }
  Write-Host 'VERSION.txt matches the shipped archive.'
  exit 0
}

[System.IO.File]::WriteAllText($outPath, $text, (New-Object System.Text.ASCIIEncoding))
Write-Host ('Wrote {0}' -f $outPath)
Write-Host ('  tag     {0}' -f $tagName)
Write-Host ('  archive {0:N0} bytes, {1} entries' -f $bytes, $entryCount)
if ($warnLine) { Write-Host ('  ' + $warnLine) -ForegroundColor Yellow }
