# CleanSnapshot.ps1 - make a version snapshot that contains nothing but mod data.
#
# WHY: version snapshots are used as known-good baselines for bisecting. Every baseline that still
# contained editor backups was untrustworthy - `v0.6-text-radar` shipped SEVENTEEN `*.bak` files,
# including ten copies of `UkraineFaction.ini.bak-*` at `Data\INI\Object\`. A bisect against such a
# tree can "restore" a file the engine then loads twice, and any BOOTED verdict from it is suspect.
#
# `Version.ps1` snapshots whatever is on disk. This wrapper copies the tree, strips backups from the
# COPY, records a manifest, and snapshots that - so the rollback target is clean by construction.
param(
  [Parameter(Mandatory=$true)][string]$Tag,
  [string]$Note = '',
  [string]$Source = 'C:\Users\libby\Default Project\mod\uk'
)
$ErrorActionPreference = 'Stop'
$w = 'C:\Users\libby\Default Project'
$clean = Join-Path $w 'mod\work\clean-snapshot-src'

if (Test-Path $clean) { Remove-Item $clean -Recurse -Force }
Copy-Item $Source $clean -Recurse -Force

$junk = @(Get-ChildItem $clean -Recurse -File | Where-Object { $_.Name -match '\.bak|\.orig|\.old|~$' })
"stripping $($junk.Count) backup/junk files from the copy"
$junk | ForEach-Object { Remove-Item $_.FullName -Force -ErrorAction SilentlyContinue }

# the integrity gates must still pass on the cleaned tree before we call it a baseline
$fail = 0
foreach ($t in @('CheckSubObjects.ps1','CheckDuplicates.ps1','IniSanity.ps1')) {
  $p = Join-Path $w ('tools\' + $t)
  if (-not (Test-Path $p)) { continue }
  $o = & powershell -NoProfile -ExecutionPolicy Bypass -File $p 2>&1
  if (($o -join "`n") -match 'RESULT: FAIL') { "  $t FAILED on the cleaned copy"; $fail++ }
  else { "  $t PASS" }
}
if ($fail -gt 0) { throw "Cleaned snapshot failed $fail integrity check(s); not snapshotting." }

# snapshot the clean copy by pointing Version.ps1's source at it
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\Version.ps1') -Tag $Tag -Note ($Note + ' [clean snapshot]') -SourceDir $clean

Remove-Item $clean -Recurse -Force -ErrorAction SilentlyContinue
"clean snapshot '$Tag' written"
