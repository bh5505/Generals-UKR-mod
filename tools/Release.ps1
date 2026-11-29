# Release.ps1 - the ONE-COMMAND release step. Stops the hand-syncing that keeps underselling the mod.
#
# WHY THIS EXISTS
#   Twice the docs described an archive the player was not running (v1.1-era README, then a
#   hand-written VERSION.txt describing v2.8 with no hash while the .big was v2.11). Every piece
#   already existed; nobody chained them, so the chain did not happen. This script IS the chain.
#
# THE RULE IT ENFORCES
#   The dist bundle only ever describes an archive whose SHA-256 it carries. Docs update in the
#   same deploy step, or the release fails.
#
# WHAT IT DOES (in order, stopping at the first failure)
#   1. tools\DeployMod.ps1      - the 24 wired gates + BigPack + install + shortcut; also copies
#                                 mod\dist-src\* into mod\dist (never runs with -SkipGates).
#   2. tools\Version.ps1        - snapshot the tree under -Tag so the new tag is the newest one.
#   3. tools\WriteDistVersion.ps1 - regenerate mod\dist-src\VERSION.txt from the packed archive
#                                   (fresh SHA-256, the new tag, the shipped file list).
#   4. copy VERSION.txt         - into mod\dist (DeployMod copied the older one in step 1).
#   5. verification, no exceptions:
#        - CheckDeployParity (fresh pack): installed == dist == a fresh pack of mod\uk
#        - WriteDistVersion -Check: VERSION.txt is not stale
#        - the SHA-256 inside VERSION.txt == the hash of mod\dist\UkraineMod.big
#      Any miss = exit 1 with the offending line.
#
# USAGE
#   powershell -NoProfile -ExecutionPolicy Bypass -File tools\Release.ps1 -Tag v2.12-my-fix -Note "what landed"
#   powershell ... -File tools\Release.ps1 -Tag auto -Note "..."   # tag derived: v<major.minor+1>-<note-slug>
#   -SkipSnapshot: re-release the current tree without a new Version.ps1 tag (rare; docs still regenerate)
param(
  [Parameter(Mandatory=$true)][string]$Tag,
  [string]$Note = '',
  [switch]$SkipSnapshot,
  [switch]$SkipShortcut
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot; if (-not $here) { $here = Split-Path -Parent $MyInvocation.MyCommand.Path }
$w = Split-Path -Parent $here
$distBig = Join-Path $w 'mod\dist\UkraineMod.big'
$verSrc  = Join-Path $w 'mod\dist-src\VERSION.txt'
$verDist = Join-Path $w 'mod\dist\VERSION.txt'

function Step($msg) { Write-Host ('RELEASE: ' + $msg) }
function Die($msg)  { Write-Host ('RELEASE FAILED: ' + $msg) -ForegroundColor Red; exit 1 }

# ---- resolve the tag ----
if ($Tag -eq 'auto') {
  $best = $null
  foreach ($d in @(Get-ChildItem (Join-Path $w 'mod\versions') -Directory -ErrorAction SilentlyContinue)) {
    if ($d.Name -match '^v(\d+)\.(\d+)') {
      $t = [pscustomobject]@{ Maj = [int]$Matches[1]; Min = [int]$Matches[2]; Name = $d.Name }
      if (-not $best -or $t.Maj -gt $best.Maj -or ($t.Maj -eq $best.Maj -and $t.Min -gt $best.Min)) { $best = $t }
    }
  }
  $maj = $(if ($best) { $best.Maj } else { 2 }); $minor = 1 + $(if ($best) { $best.Min } else { 11 })
  $slug = ($Note.ToLowerInvariant() -replace '[^a-z0-9]+','-').Trim('-')
  if ($slug.Length -gt 24) { $slug = $slug.Substring(0,24).Trim('-') }
  $Tag = ('v{0}.{1}-{2}' -f $maj, $minor, $(if ($slug) { $slug } else { 'release' }))
  Step ("derived tag {0}" -f $Tag)
}

# ---- 1. deploy: gates + pack + install + shortcut + dist extras ----
Step 'deploy (24 gates + pack + install)...'
$deployArgs = @('-NoProfile','-ExecutionPolicy','Bypass','-File',(Join-Path $w 'tools\DeployMod.ps1'))
if ($SkipShortcut) { $deployArgs += '-SkipShortcut' }
& powershell @deployArgs
if ($LASTEXITCODE -ne 0) { Die 'DeployMod.ps1 failed (gate or deploy). Nothing released.' }

# ---- 2. snapshot ----
if (-not $SkipSnapshot) {
  Step ('snapshot ' + $Tag + '...')
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\Version.ps1') -Tag $Tag -Note $Note
  if ($LASTEXITCODE -ne 0) { Die 'Version.ps1 failed.' }
}

# ---- 3. regenerate VERSION.txt from the archive that just shipped ----
Step 'regenerate VERSION.txt from the packed archive...'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\WriteDistVersion.ps1')
if ($LASTEXITCODE -ne 0) { Die 'WriteDistVersion.ps1 failed.' }

# ---- 4. sync the regenerated VERSION.txt into dist ----
Copy-Item $verSrc $verDist -Force
Step 'VERSION.txt synced into mod\dist.'

# ---- 5. verification: the bundle describes the bytes it carries ----
Step 'verify parity (installed == dist == fresh pack)...'
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\CheckDeployParity.ps1')
if ($LASTEXITCODE -ne 0) { Die 'CheckDeployParity (fresh pack) failed.' }

& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $w 'tools\WriteDistVersion.ps1') -Check
if ($LASTEXITCODE -ne 0) { Die 'VERSION.txt is stale.' }

$docHash = ((Get-Content $verDist) | Where-Object { $_ -match '^SHA-256\s*:\s*(\S+)' } | ForEach-Object { $Matches[1] } | Select-Object -First 1)
$bigHash = (Get-FileHash $distBig -Algorithm SHA256).Hash
if (-not $docHash) { Die 'VERSION.txt carries no SHA-256 line - the bundle describes nothing.' }
if ($docHash -ne $bigHash) { Die ('VERSION.txt hash ' + $docHash + ' != dist archive hash ' + $bigHash) }

$readme = Get-Content (Join-Path $w 'mod\dist\READ-ME-FIRST.md') -Raw
$docTag = $null
if ($readme -match 'build\s+`?(v[\w\.\-]+)`?') { $docTag = $Matches[1] }
if ($docTag -and $docTag -notmatch [regex]::Escape($Tag)) {
  Write-Host ('RELEASE WARNING: READ-ME-FIRST.md says "' + $docTag + '" but the released tag is ' + $Tag +
              '. Update mod\dist-src\READ-ME-FIRST.md and re-run Release.ps1.') -ForegroundColor Yellow
}

Write-Host ''
Write-Host ('RELEASE OK: ' + $Tag) -ForegroundColor Green
Write-Host ('  archive : {0}  ({1:N0} bytes)' -f $bigHash, (Get-Item $distBig).Length)
Write-Host ('  docs    : VERSION.txt carries the same hash; READ-ME-FIRST.md must quote ' + $Tag)
