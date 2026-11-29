# Version.ps1 - snapshot / list / compare campaign versions.
# A version = the whole ship tree (mod\uk) + the faction INI + a manifest of gate results.
# Snapshots live in mod\versions\<tag>\ so any batch can be reverted or diffed after review.
param(
  [string]$Tag = '',
  [string]$Note = '',
  [switch]$List,
  [switch]$Compare,
  [string]$ShipDir = 'C:\Users\libby\Default Project\mod\uk',
  [string]$VerDir  = 'C:\Users\libby\Default Project\mod\versions'
)
$ErrorActionPreference = 'Stop'

$tags = @()
if (Test-Path $VerDir) {
  # Sort NUMERICALLY, not lexically. A plain 'Sort-Object Name' puts v2.9 AFTER v2.21, because '9' > '2'
  # as a string, so $tags[-1] selected the OLDEST version as "latest" and -Compare then reported drift
  # against the wrong baseline (it overstated drift about 8x).
  # Tags look like 'v2.21-decoy-sustainment' and 'v2.15a-decoy-csf': v + major.minor + optional letter
  # + optional '-suffix'. So [version] cannot parse them directly - extract the leading numeric core
  # first, and let the letter order after it (2.15 < 2.15a < 2.15b < 2.16).
  $tags = @(Get-ChildItem $VerDir -Directory | ForEach-Object { $_.Name } | Sort-Object -Property @{
      Expression = {
        # Major and minor MUST be parsed as separate integers. Casting '2.10' straight to a number
        # gives 2.1, which collides with '2.1' and re-breaks the ordering (that mistake was made and
        # caught here). Encode the trailing letter as a 3rd [version] component so that
        # 2.15.0 < 2.15.1 (v2.15a) < 2.15.2 (v2.15b) < 2.16.0.
        $m = [regex]::Match($_, '^[vV]?(\d+)\.(\d+)([a-zA-Z]?)')
        if (-not $m.Success) { return [version]'0.0.0' }
        $major = [int]$m.Groups[1].Value
        $minor = [int]$m.Groups[2].Value
        $letter = 0
        if ($m.Groups[3].Value) { $letter = [int][char]::ToUpperInvariant($m.Groups[3].Value[0]) - 64 }
        return [version]("$major.$minor.$letter")
      }
    })
}

if ($List) {
  if ($tags.Count -eq 0) { 'no versions yet'; return }
  '{0,-22} {1,-8} {2,10} {3}' -f 'TAG', 'FILES', 'BYTES', 'NOTE'
  foreach ($t in $tags) {
    $man = Join-Path $VerDir ($t + '\manifest.txt')
    $files = (Get-ChildItem (Join-Path $VerDir $t) -Recurse -File | Where-Object { $_.Name -ne 'manifest.txt' })
    $bytes = ($files | Measure-Object -Property Length -Sum).Sum
    $note = ''
    if (Test-Path $man) {
      $nl = Select-String -Path $man -Pattern '^note:\s*(.*)$'
      if ($nl) { $note = $nl.Matches[0].Groups[1].Value }
    }
    '{0,-22} {1,-8} {2,10:N0} {3}' -f $t, $files.Count, $bytes, $note
  }
  return
}

if ($Compare) {
  # compare the live tree against the newest version
  if ($tags.Count -eq 0) { 'no versions to compare against'; return }
  $latest = $tags[-1]
  $old = Join-Path $VerDir $latest
  $a = Get-ChildItem $old -Recurse -File | Where-Object { $_.Name -ne 'manifest.txt' }
  $diff = 0
  foreach ($f in $a) {
    $rel = $f.FullName.Substring($old.Length + 1)
    $cur = Join-Path $ShipDir $rel
    if (-not (Test-Path $cur)) { "REMOVED  $rel"; $diff++; continue }
    $h1 = (Get-FileHash $f.FullName -Algorithm SHA1).Hash
    $h2 = (Get-FileHash $cur -Algorithm SHA1).Hash
    if ($h1 -ne $h2) { "CHANGED  $rel"; $diff++ }
  }
  foreach ($f in (Get-ChildItem $ShipDir -Recurse -File)) {
    $rel = $f.FullName.Substring($ShipDir.Length + 1)
    if (-not (Test-Path (Join-Path $old $rel))) { "ADDED    $rel"; $diff++ }
  }
  "`n$diff differences vs $latest"
  return
}

if (-not $Tag) { throw 'specify -Tag <name> (or -List / -Compare)' }
$dest = Join-Path $VerDir $Tag
if (Test-Path $dest) { throw "version '$Tag' already exists (versions are immutable - use a new tag)" }
New-Item -ItemType Directory -Force $dest | Out-Null
Copy-Item (Join-Path $ShipDir '*') $dest -Recurse -Force

$files = Get-ChildItem $dest -Recurse -File
$bytes = ($files | Measure-Object -Property Length -Sum).Sum
$ini = Join-Path $ShipDir 'Data\INI\Object'
$iniLines = 0
if (Test-Path $ini) {
  # The faction is split into Ukr-NNN_*.ini files; count the whole layer. Reading only the retired
  # single file silently reported iniLines: 0 on every tag.
  $factionFiles = @(Get-ChildItem $ini -Filter '*.ini' | Where-Object {
    $_.Name -match '^Ukr-\d{3}_' -or $_.Name -eq 'UkraineFaction.ini'
  })
  foreach ($ff in $factionFiles) { $iniLines += (Get-Content $ff.FullName).Count }
}

$manifest = @(
  ('tag: ' + $Tag),
  ('created: ' + (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')),
  ('note: ' + $Note),
  ('files: ' + $files.Count),
  ('bytes: ' + $bytes),
  ('iniLines: ' + $iniLines)
)
[System.IO.File]::WriteAllLines((Join-Path $dest 'manifest.txt'), $manifest, (New-Object System.Text.UTF8Encoding($false)))
"snapshot '$Tag' -> $dest"
$manifest | ForEach-Object { '   ' + $_ }
